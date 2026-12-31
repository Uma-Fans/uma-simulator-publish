"""Check compiler-resolved boundaries, including aliases, wildcard imports and anonymous classes."""

import os
import re
import subprocess
import sys
import tempfile
from collections import defaultdict
from graphlib import CycleError, TopologicalSorter
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[2] / "backend"
SOURCES = BACKEND / "src/main/scala/services"
JDK = Path(os.environ["JAVA_HOME"]) / "bin" if "JAVA_HOME" in os.environ else None


def java(tool):
    return str(JDK / tool) if JDK else tool


def references(classes):
    output = subprocess.check_output([java("jdeps"), "-q", "-verbose:class", "-filter:none",
                                      "--ignore-missing-deps", str(classes)], text=True)
    edges = set()
    for line in output.splitlines():
        row = line.split()
        if len(row) >= 3 and row[1] == "->" and row[0].startswith("services."):
            a, b = (name.split("$", 1)[0] for name in (row[0], row[2]))
            if a != b:
                edges.add((a, b))
    if not edges:
        raise RuntimeError("No compiled service references found")
    return edges


# These operations work only on values already selected by the caller. Keep a
# small explicit set so a new database-free calculation is a reviewable decision.
DECISIONS = {
    "services.npc.api.PlanNpcTurnMessage", "services.npc.api.EvaluateInvitationsMessage",
    "services.skills.api.NpcPurchaseMessage", "services.skills.api.ShareHintMessage",
    "services.skills.api.SkillOffersMessage", "services.training.api.ResolveWorkoutsMessage",
    "services.training.api.TrainingOptionsMessage",
}

# jdeps sees dependencies on JDK/library classes too. Keep immutable values such
# as Instant and UUID usable, but keep time sources, SQL and running work out of
# the value layer. Allocation of random IDs is checked at source below.
EFFECT_TYPES = {
    "java.time.Clock", "java.time.InstantSource", "java.lang.System", "java.lang.Runtime",
    "java.lang.Thread", "java.util.Random", "java.security.SecureRandom", "scala.util.Random",
    "java.io.File", "java.io.InputStream", "java.io.OutputStream",
}
EFFECT_PACKAGES = ("cats.effect.", "fs2.", "org.http4s.", "java.sql.", "javax.sql.", "java.nio.file.",
                   "java.util.concurrent.", "scala.concurrent.Future", "scala.io.")


def report(edges):
    categories = defaultdict(set)
    for a, b in edges:
        if not b.startswith("services."):
            continue
        pair = (a.split(".")[1], b.split(".")[1])
        if pair[0] == pair[1]:
            continue
        if ".objects." in b:
            category = "values"
        elif ".routes." in a or a in {"services.system.Server", "services.system.Schema"}:
            category = "assembly"
        elif ".tables." in b:
            category = "tables"
        elif ".api." in b and b.endswith("Message"):
            category = "messages"
        else:
            category = "other"
        categories[category].add(pair)
    print("Directed service pairs:", len(set().union(*categories.values())),
          {k: len(v) for k, v in sorted(categories.items())})


def violations(edges):
    bad = set()
    calls = defaultdict(set)
    coordinator = "services.career.api.turn.ResolveTurnMessage"
    for a, b in sorted(edges):
        domain = a.split(".")[1]
        local = b.startswith(f"services.{domain}.")
        if ".objects." in a and (b in EFFECT_TYPES or b.startswith(EFFECT_PACKAGES)):
            bad.add(f"Effect in a data type: {a} -> {b}")
        if ".tables." not in a and b in {"java.sql.Statement", "java.sql.PreparedStatement",
                                          "java.sql.CallableStatement", "java.sql.DriverManager",
                                          "java.sql.ResultSet", "javax.sql.DataSource"}:
            bad.add(f"SQL outside a table: {a} -> {b}")
        if not b.startswith("services."):
            continue
        if a == "services.system.tables.Database" and not local:
            bad.add(f"Business dependency in connection management: {b}")
        if a == "services.system.routes.APIMessageRouter" and not local and ".objects." not in b:
            bad.add(f"Business implementation in the router: {b}")
        if a == "services.system.routes.GameHttp" and not local:
            bad.add(f"Business implementation in HTTP: {b}")
        if ".objects." in a and ".objects." not in b:
            bad.add(f"Effect in a data type: {a} -> {b}")
        if ".utils." in b and not local:
            bad.add(f"Foreign private helper: {a} -> {b}")
        if (".tables." in b and not local and a != "services.system.Schema"
                and not b.endswith("Table") and b != "services.system.tables.Database"
                and not (b == "services.system.tables.TableInitializer" and ".tables." in a
                         and a.endswith("TableInitializer"))):
            bad.add(f"Foreign table implementation: {a} -> {b}")
        if (".utils." in a and a not in {"services.race.utils.LiveRace", "services.race.utils.RaceWriter"}
                and (".tables." in b or ".routes." in b or b.endswith("Message"))):
            bad.add(f"Rule helper calling an operation: {a} -> {b}")
        if ".objects." in b:
            continue
        if ".tables." in a and b != "services.system.api.RuleViolation" and not (
                ".tables." in b or (local and ".utils." in b)):
            bad.add(f"Table calling an operation: {a} -> {b}")
        if ".api." in a and not (".api." in b or ".tables." in b or ".utils." in b or ".routes." in b):
            bad.add(f"API calling assembly: {a} -> {b}")
        if ".api." in a and ".routes." in b:
            bad.add(f"API calling transport: {a} -> {b}")
        if ".api." in a and b == "services.system.tables.Database":
            bad.add(f"Nested transaction in API: {a}")
        if a.startswith("services.career.api.state.") and not (
                b.startswith(("services.career.tables.", "services.career.api.state.",
                              "services.catalog.api.", "services.system.api."))):
            bad.add(f"State operation calling feature: {a} -> {b}")
        if a.endswith(".BeginTrainingMessage") and b.endswith(".PreviewInvitationMessage"):
            bad.add(f"Enrollment through preview: {a}")
        if a in DECISIONS and (".tables." in b or (b.endswith("Message") and b not in DECISIONS
                                                   and not b.startswith("services.system.api."))):
            bad.add(f"Calculation reaching a command or storage: {a} -> {b}")
        if ".api." in a and ".api." in b and b.endswith("Message"):
            calls[a].add(b)
    try:
        list(TopologicalSorter(calls).static_order())
    except CycleError as cycle:
        bad.add("Execution cycle: " + " -> ".join(cycle.args[1]))
    todo = list(calls[coordinator])
    seen = set()
    while todo:
        node = todo.pop()
        if node == coordinator:
            bad.add("Reverse call into the turn coordinator")
        if node not in seen:
            seen.add(node)
            todo.extend(calls[node])
    return bad


def source_checks(sources=SOURCES):
    for path in sources.rglob("*.scala"):
        text = path.read_text()
        parts = path.relative_to(sources).parent.parts
        package = "services." + ".".join(parts)
        if not re.search(r"^package\s+" + re.escape(package) + r"\s*$", text, re.MULTILINE):
            yield f"Expected package {package} in {path.name}"
        if "utils" in parts:
            owner = f"private[{parts[0]}]"
            holders = re.findall(r"^((?:[\w\[\]]+[ \t]+)*)(?:class|object|trait|type|enum)\b", text, re.MULTILINE)
            if any(owner not in modifiers.split() and "private" not in modifiers.split()
                   for modifiers in holders):
                yield f"Utility not scoped to {parts[0]} in {path.name}"
            if re.search(r"^(?:  )?(?:(?:override|inline|final|transparent|implicit)\s+)*def\s+", text, re.MULTILINE):
                yield f"Public utility method in {path.name}"
            if re.search(r"^[ \t]*private\[(?!" + re.escape(parts[0]) + r"\])\w+\]", text, re.MULTILINE):
                yield f"Wrong utility owner in {path.name}"
        if "objects" in parts and re.search(r"\b(?:randomUUID|currentTimeMillis|nanoTime)\s*\(", text):
            yield f"Non-deterministic data type in {path.name}"
        if re.search(r"\b(?:unsafeRunSync|unsafeRunAndForget|Deferred\.unsafe)\b", text):
            yield f"Unsafe effect execution in {path.name}"
        if "tables" not in parts:
            if re.search(r"\.(?:prepareStatement|prepareCall|createStatement)\s*\(", text):
                yield f"SQL bypass in {path.name}"
        elif re.search(r"^  (?!private )\w* *val \w+Sql\b", text, re.MULTILINE):
            yield f"Published SQL in {path.name}"
        if path.name.endswith("Table.scala") and path.parent.name != path.stem:
            yield f"Wrong table directory: {path.name}"
        if path.name.endswith("Table.scala") and not path.with_name(path.stem + "Initializer.scala").exists():
            yield f"Missing initializer: {path.name}"
        if "api" in parts and path.name.endswith("Message.scala") and path.stem not in {
                "APIMessage", "NoRequestMessage"}:
            if not re.search(r"final case class " + path.stem + r"\b", text):
                yield f"Missing executable message: {path.name}"
            if not re.search(r"def\s+plan\s*\(\s*connection\s*:\s*Connection\s*\)\s*:\s*IO\[", text):
                yield f"Missing plan: {path.name}"


def signature_checks(classes):
    """Read JVM signatures, including Scala module methods and static forwarders."""
    names = sorted(".".join(p.relative_to(classes).with_suffix("").parts)
                   for p in (classes / "services").rglob("*.class")
                   if ("tables" in p.parts and p.name.endswith(("Table.class", "Table$.class")))
                   or ("api" in p.parts and p.name.endswith("Message.class")
                       and p.stem not in {"APIMessage", "NoRequestMessage"}))
    if not names:
        raise RuntimeError("No compiled tables or messages found")
    # FQCNs keep this one invocation short even for deep checkout paths on Windows.
    output = subprocess.check_output([java("javap"), "-J-Duser.language=en", "-public", "-s",
                                      "-classpath", str(classes), *names], text=True)
    found = set()
    for header, name, body in re.findall(
            r"^([^\n]*\bclass (services\.[\w.$]+)[^\n]*) \{\n([\s\S]*?)^\}", output, re.MULTILINE):
        found.add(name)
        public = re.findall(r"^  public (.+)\n\s+descriptor: (\S+)", body, re.MULTILINE)
        if name.endswith("Message"):
            plans = [signature for declaration, signature in public if " plan(" in declaration]
            if (not re.search(r"\bservices\.system\.api\.(?:API|NoRequest)Message<", header)
                    or plans != ["(Ljava/sql/Connection;)Lcats/effect/IO;"]):
                yield f"Invalid executable message signature: {name}"
            continue
        for declaration, signature in public:
            # The module singleton, static initializer and Scala default parameter getters
            # are compiler artifacts. SQL values, aliases and row mappers are not.
            if (declaration.endswith(" MODULE$;") or declaration == "static {};"
                    or re.search(r"\$default\$\d+\(", declaration) or declaration.startswith(name + "(")):
                continue
            if (not signature.startswith("(Ljava/sql/Connection;") or not signature.endswith(")Lcats/effect/IO;")
                    or "cats.effect.IO<" not in declaration
                    or re.search(r"\b(?:java|javax)\.sql\.", declaration.replace("(java.sql.Connection", "("))):
                yield f"Invalid public table signature: {name} -> {declaration}"
    if found != set(names):
        raise RuntimeError(f"Could not inspect compiled symbols: {sorted(set(names) ^ found)}")


def self_test(classpath):
    state = "services.career.api.state.AccessCareerMessage"
    rest = "services.career.api.RestMessage"
    view = "services.career.api.ResumeCareerMessage"
    rules = "services.training.api.ResolveWorkoutsMessage"
    allowed = {(rest, state), (rest, "services.skills.tables.SkillBookTable.SkillBookTable"),
               (rules, "services.skills.api.ShareHintMessage"), (view, "services.training.objects.TrainingSession")}
    allowed.update({("services.skills.objects.Record", "java.time.Instant"),
                    ("services.skills.tables.SkillBookTable.SkillBookTable", "services.system.api.RuleViolation")})
    if violations(allowed):
        raise AssertionError("A legitimate public Table or message was rejected")
    for disallowed in [{(rest, "services.system.tables.TableInitializer")}, {(rules, rest)},
                       {(rest, view), (view, rest)}, {(view, "java.sql.PreparedStatement")},
                       {(view, "services.npc.utils.Decisions")}, {(state, rest)}]:
        if not violations(disallowed):
            raise AssertionError(f"Uncaught dependency: {disallowed}")
    with tempfile.TemporaryDirectory(prefix="tracen-dependency-") as tmp:
        fixtures = {
            "Forbidden": """
package services.career.api.state;
import services.career.api.turn.*;
final class Forbidden {
  Object run(ResolveTurnMessage turn, java.sql.Connection c) { return turn.plan(c); }
}
""",
            "ClockValue": "package services.skills.objects; final class ClockValue { java.time.Clock clock; }",
            "Pending": "package services.career.objects; final class Pending { cats.effect.IO<String> pending; }",
            "ExampleMessage": """
package services.career.api;
public final class ExampleMessage {
  public Class<?> plan(java.sql.Connection c) { return services.system.Server.class; }
}
""",
            "ExampleTable": """
package services.skills.tables;
public final class ExampleTable {
  public String exposedSql() { return "SELECT 1"; }
  public cats.effect.IO<java.sql.ResultSet> rows(java.sql.Connection c) { return null; }
  Object run(services.career.api.RestMessage rest, java.sql.Connection c) { return rest.plan(c); }
}
""",
            "Allowed": """
package services.career.api;
final class Allowed {
  Object read(java.sql.Connection c, services.career.objects.CareerId id) {
    return services.skills.tables.SkillBookTable.SkillBookTable.all(c, id);
  }
}
""",
        }
        files = []
        for name, body in fixtures.items():
            source = Path(tmp) / f"{name}.java"
            source.write_text(body)
            files.append(str(source))
        subprocess.run([java("javac"), "-proc:none", "-classpath", classpath, "-d", tmp, *files], check=True)
        edges = references(tmp)
        if ("services.career.api.Allowed", "services.skills.tables.SkillBookTable.SkillBookTable") not in edges:
            raise AssertionError("The public table control did not compile to a dependency")
        issues = violations(edges)
        required = {
            "State operation calling feature: services.career.api.state.Forbidden -> " +
            "services.career.api.turn.ResolveTurnMessage",
            "Effect in a data type: services.skills.objects.ClockValue -> java.time.Clock",
            "Effect in a data type: services.career.objects.Pending -> cats.effect.IO",
            "API calling assembly: services.career.api.ExampleMessage -> services.system.Server",
            "Table calling an operation: services.skills.tables.ExampleTable -> services.career.api.RestMessage",
        }
        if not required <= issues or any("Allowed" in issue for issue in issues):
            raise AssertionError(f"Incorrect compiled dependency decisions: {issues}")
        signatures = set(signature_checks(Path(tmp)))
        for failure in ("ExampleMessage", "exposedSql", "rows("):
            if not any(failure in issue for issue in signatures):
                raise AssertionError(f"Missed invalid compiled signature: {failure}")
        root = Path(tmp) / "sources"
        utilities = root / "skills/utils"
        utilities.mkdir(parents=True)
        sample = utilities / "Rules.scala"
        sample.write_text("package services.skills.utils\nprivate[skills] object Rules:\n  private[skills] def cost = 1")
        if set(source_checks(root)):
            raise AssertionError("Scoped utility was rejected")
        sample.write_text("package services.skills.utils\nobject Rules:\n  final inline def cost = 1")
        findings = set(source_checks(root))
        if len(findings) != 2:
            raise AssertionError(f"Missed public utility or method: {findings}")


if __name__ == "__main__":
    classes = Path(sys.argv[1]) if len(sys.argv) > 1 else next((BACKEND / "target").glob("scala-*/classes"))
    classpath = sys.argv[2] if len(sys.argv) > 2 else str(classes) + os.pathsep + str(BACKEND / "target/stage/lib/*")
    edges = references(classes)
    report(edges)
    errors = sorted(violations(edges) | set(source_checks()) | set(signature_checks(classes)))
    if errors:
        sys.exit("\n".join(errors))
    self_test(classpath)
    print("Service dependencies, JVM signatures, SQL ownership and compiled boundary fixtures passed.")
