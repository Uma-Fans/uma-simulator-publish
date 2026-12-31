package services.race

import services.catalog.CatalogFixture
import services.catalog.objects.*
import services.career.objects.RunnerId
import services.race.objects.*
import services.race.utils.RaceEngine

private[race] object FieldFixture:
  val data = CatalogFixture.current

  def geometry(id: Int): CoursePath = CatalogFixture.path(CourseId(id))

  def engine(id: Int = 10606, count: Int = 9, seed: Long = 6842, human: Boolean = true): RaceEngine =
    val entries = Vector(100101,100201,112001,101301,105802,106601,109701,112701,100301).take(count)
      .zipWithIndex.map { (profile, i) =>
        val p = data.profiles(ProfileId(profile))
        RaceEntry(RunnerId(i + 1), p.profileId, Style.fromOrdinal(i % 4), p.stats, p.aptitudes,
          p.uniqueVersions.takeRight(1) ++ p.offers)
      }
    val path = geometry(id)
    val setup = RaceSetup(AttemptId("test"), CourseId(id), Option.when(human)(RunnerId(1)), entries,
      seed, Condition.Firm, 1, 1, data.version, path.version, seed)
    new RaceEngine(setup, data, path)

  val trace = Vector(AppliedInput(0,RaceInput(0,1.0,1.0,0)), AppliedInput(50,RaceInput(1,.3,0,0)),
    AppliedInput(150,RaceInput(2,.2,-1,0)), AppliedInput(220,RaceInput(3,.15,0,0)),
    AppliedInput(1000,RaceInput(4,.7,0,.8)))
