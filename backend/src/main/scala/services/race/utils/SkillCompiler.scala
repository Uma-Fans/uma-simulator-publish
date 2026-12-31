package services.race.utils

import services.catalog.objects.*

/** A group is a disjunction of conjunctions. Preconditions latch until activation. */
private[race] final case class Trigger(
    key: Int, group: ConditionGroup, before: Vector[Vector[SkillCondition]],
    when: Vector[Vector[SkillCondition]], continuation: Boolean
)

private[race] object SkillCompiler:
  private val term = raw"([a-z_0-9]+)(==|!=|>=|<=|<|>)(-?\d+)".r
  private val supported = Set(1,2,3,4,5,8,9,10,21,22,27,28,31,32,35)
  private val targets = Set(0,9,10,18,20)

  private[race] def compile(skills: Map[SkillId, SkillDefinition]): Map[SkillId, Vector[Trigger]] =
    def parse(s: String): Vector[Vector[SkillCondition]] =
      s.split("@", -1).toVector.map(_.split("&", -1).toVector.map {
        case term(field, comparison, value) =>
          val name = Predicate.valueOf(field)
          if name == Predicate.is_used_skill_id then require(skills.contains(SkillId(value.toInt)))
          SkillCondition(name, Relation.values.find(_.symbol == comparison).get, value.toInt)
        case other => throw IllegalArgumentException("Bad skill expression " + other)
      })
    skills.map { (id, definition) =>
      require(definition.groups.nonEmpty && definition.groups.length < 10)
      id -> definition.groups.zipWithIndex.map { (group, i) =>
        require(group.effects.forall(e => supported(e.kind) && targets(e.target) &&
          (e.additional == 0 || e.additional == 1)), s"Unknown effect: $id")
        val cond = parse(group.condition)
        Trigger(id.value * 10 + i, group, group.precondition.map(parse).getOrElse(Vector.empty),
          cond, cond.flatten.exists(_.name == Predicate.is_activate_other_skill_detail))
      }
    }

  /** Draw windows once, outside the simulation tick. Each activation has its own stable key. */
  private[race] def windows(t: Trigger, track: CourseProgress, runner: Int, seed: Long): Trigger =
    import Predicate.*
    val corners = track.layout.corners.map(c => (c.start.toDouble, c.end.toDouble))
    def bind(c: SkillCondition): SkillCondition =
      val i = c.threshold
      def draw(n: Int): Double = Draw.unit(seed, runner, t.key, c.name.ordinal * 128 + i * 8 + n)
      val options: Vector[(Double, Double)] = c.name match
        case Predicate.phase_random | Predicate.phase_firsthalf_random | Predicate.phase_firstquarter_random | Predicate.phase_laterhalf_random =>
          val a = track.limits(i)
          val b = track.limits(i + 1)
          val mid = (a + b) / 2
          c.name match
            case Predicate.phase_firsthalf_random => Vector(a -> mid)
            case Predicate.phase_firstquarter_random => Vector(a -> (a + (b - a) / 4))
            case Predicate.phase_laterhalf_random => Vector(mid -> b)
            case _ => Vector(a -> b)
        case Predicate.corner_random =>
          track.layout.corners.findLast(_.number == i).map(k => k.start.toDouble -> k.end.toDouble).toVector
        case Predicate.is_finalcorner_random => corners.takeRight(1)
        case Predicate.all_corner_random => corners
        case Predicate.straight_random => track.layout.straights.map(s => s.start.toDouble -> s.end.toDouble)
        case _ => return c
      def choose(rest: Vector[(Double, Double)], n: Int): Vector[Double] =
        if rest.isEmpty || n >= 4 then Vector.empty
        else
          val index = (draw(2 * n) * rest.size).toInt
          val (a, b) = rest(index)
          val start = a + draw(2 * n + 1) * (b - a - 10).max(0)
          if c.name != all_corner_random then Vector(start)
          else
            val next = Option.when(start + 20 <= b)(start + 10 -> b).toVector ++ rest.drop(index + 1)
            start +: choose(next, n + 1)
      c.copy(windows = choose(options, 0))
    t.copy(when = t.when.map(_.map(bind)), before = t.before.map(_.map(bind)))
