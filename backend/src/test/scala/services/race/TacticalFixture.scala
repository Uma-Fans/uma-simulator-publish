package services.race

import services.catalog.objects.*
import services.race.objects.*
import services.race.utils.RaceEngine

/** A controlled experiment: one runner, middle lane, all A, no skills, raw stats 100. */
private[race] object TacticalFixture:
  private val a = Grade.A
  private val aptitudes = Aptitudes(a,a,a,a,a,a,a,a,a,a)
  private val baseline = FieldFixture.engine(10301,1,42L).setup
  private val template = baseline.entries.head.copy(aptitudes = aptitudes, skills = Vector.empty)

  def solo(course: Int, style: Style = Style.PaceChaser, version: Int = RaceSetup.Tactical,
      seed: Long = 42L, ground: Condition = Condition.Firm, stamina: Int = 100, guts: Int = 100,
      skills: Vector[SkillId] = Vector.empty): RaceEngine =
    val path = FieldFixture.geometry(course)
    val entry = template.copy(style = style, stats = Stats(100,stamina,100,guts,100), skills = skills)
    val setup = baseline.copy(courseId = path.courseId,pathVersion = path.version,entries = Vector(entry),
      manualMovement = Some(true),physicsVersion = Some(version),seed = seed,condition = ground)
    RaceEngine(setup,FieldFixture.data,path)

  def forward(tick: Int, effort: Double = 0.0): RaceInput = RaceInput(tick,1,0,effort)

  def finish(race: RaceEngine, pushRemaining: Double = 0): Motion =
    var state = race.initial
    while state.field.head.finish.isEmpty && state.tick < 6000 do
      val push = race.track.length - state.field.head.metres <= pushRemaining
      state = race.advance(state,Some(forward(state.tick,if push then 1 else 0)))
    require(state.field.head.finish.isDefined)
    state.field.head
