import scala.sys.process._

ThisBuild / scalaVersion := "3.3.9"
ThisBuild / version := "2.0.0"
name := "tracen"
Compile / mainClass := Some("services.system.Server")
scalacOptions ++= Seq("-deprecation", "-feature", "-unchecked", "-Wunused:imports", "-Wconf:src=.*GameHttp.scala&id=E029:error", "-release:21")
libraryDependencies ++= Seq(
  "org.typelevel" %% "cats-effect" % "3.7.1",
  "io.circe" %% "circe-generic" % "0.14.15",
  "io.circe" %% "circe-parser" % "0.14.15",
  "org.http4s" %% "http4s-ember-server" % "0.23.39",
  "org.http4s" %% "http4s-dsl" % "0.23.39",
  "org.xerial" % "sqlite-jdbc" % "3.50.3.0",
  "org.postgresql" % "postgresql" % "42.7.8",
  "com.zaxxer" % "HikariCP" % "7.0.2",
  "ch.qos.logback" % "logback-classic" % "1.5.20",
  "org.scalameta" %% "munit" % "1.1.1" % Test
)
// Separate fixture databases allow parallel suites. Cap JDBC pools even on large build hosts.
Test / parallelExecution := true
Global / concurrentRestrictions += Tags.limit(Tags.Test, 4)

lazy val Tooling = config("tooling").extend(Compile)
configs(Tooling)
inConfig(Tooling)(Defaults.configSettings)
Global / excludeLintKeys += Tooling / semanticdbTargetRoot
Tooling / dependencyClasspath := (Compile / fullClasspath).value

lazy val generateApi = taskKey[Unit]("Generate Godot protocol files")
lazy val checkApi = taskKey[Unit]("Check generated Godot files, public Scala counterparts and UIDs")
lazy val checkArchitecture = taskKey[Unit]("Verify compiled service dependencies and SQL ownership")

def godotApi(check: Boolean) = Def.task {
  val api = baseDirectory.value.getParentFile / "game" / "main" / "apis"
  val sources = (Compile / scalaSource).value / "services"
  val args = Seq(api.getAbsolutePath, sources.getAbsolutePath) ++ (if (check) Seq("--check") else Nil)
  (Tooling / runner).value.run("services.system.routes.GenerateGodot",(Tooling / fullClasspath).value.files,
    args,streams.value.log).get
  val venue = api.getParentFile / "career" / "workouts" / "venue_data.gd"
  (Tooling / runner).value.run("services.catalog.ExportVenues",(Tooling / fullClasspath).value.files,
    Seq(venue.getAbsolutePath) ++ (if (check) Seq("--check") else Nil),streams.value.log).get
}

generateApi := godotApi(false).value
checkApi := godotApi(true).value
checkArchitecture := {
  val root = baseDirectory.value.getParentFile
  val classes = (Compile / classDirectory).value
  val cp = (Compile / fullClasspath).value.files.mkString(java.io.File.pathSeparator)
  val python = sys.env.getOrElse("PYTHON", if (scala.util.Properties.isWin) "python" else "python3")
  if (Process(Seq(python,"-B","tools/backend/check_architecture.py",classes.getAbsolutePath,cp),root).! != 0)
    sys.error("Invalid service dependency")
}

lazy val stage = taskKey[File]("Stage the server and dependencies for a local or hosted installation")
stage := {
  val dir = target.value / "stage" / "lib"
  val files = (Runtime / dependencyClasspath).value.map(_.data).filter(_.isFile) :+ (Compile / packageBin).value
  IO.delete(dir)
  IO.createDirectory(dir)
  IO.copy(files.map(f => f -> (dir / f.getName)))
  val courses = dir.getParentFile / "courses"
  IO.delete(courses)
  val tools = (Tooling / fullClasspath).value.files
  val venues = baseDirectory.value.getParentFile / "game/main/career/workouts/venue_data.gd"
  (Tooling / runner).value.run("services.catalog.ExportVenues",tools,Seq(venues.getAbsolutePath,"--check"),streams.value.log).get
  (Tooling / runner).value.run("services.race.ValidateSkills",tools,Nil,streams.value.log).get
  (Tooling / runner).value.run("services.catalog.PackCourses",tools,
    Seq(courses.getAbsolutePath), streams.value.log).get
  dir.getParentFile
}

Compile / resourceGenerators += Def.task {
  val root = baseDirectory.value.getParentFile
  val catalog = (Compile / resourceManaged).value / "catalog.json"
  val python = sys.env.getOrElse("PYTHON", if (scala.util.Properties.isWin) "python" else "python3")
  val result = Process(Seq(python, "-B", "tools/backend/build_catalog.py", catalog.getAbsolutePath), root).!
  if (result != 0) sys.error("Could not build the pinned gameplay catalog")
  Seq(catalog)
}.taskValue

lazy val checkGodot = taskKey[Unit]("Run the headless P3 contract against Scala fixtures without campus assets")
checkGodot := {
  (Test / test).value
  checkApi.value
  val mac = file("/Applications/Godot.app/Contents/MacOS/Godot")
  val godot = sys.env.getOrElse("GODOT", if (mac.canExecute) mac.getPath else "godot")
  val root = baseDirectory.value.getParentFile
  val output = new StringBuilder
  val logger = ProcessLogger(line => { println(line); output.append(line).append('\n') })
  val code = Process(Seq(godot, "--headless", "--path", ".", "--script", "res://tools/backend/service/check_api.gd"), root).!(logger)
  val log = output.toString
  if (code != 0 || log.contains("SCRIPT ERROR:") || !log.contains("P3 Godot contracts passed"))
    sys.error("Godot contract check failed")
}
