package services.training.utils

import scala.util.Random
import services.catalog.objects.ActivityKind
import services.catalog.objects.venues.VenueLayout
import services.training.objects.*

/** Coordinates in metres on the academy X/Z plane. Heights, contacts, and rendering belong
  * to the campus physics scene. The frozen course is also the scoring reference after a resume.
  */
private[training] object FieldCourses:
  private val questions = Vector(
    ("A long race starts in heavy traffic. What should you conserve?",Vector("HP","Starting gate","Skill points"),0),
    ("Which stat increases the HP you start a race with?",Vector("Wit","Stamina","Guts"),1),
    ("A rival blocks the rail. Where can you pass?",Vector("Through her","Through the rail","An open gap"),2),
    ("Which aptitude matters most on a turf track?",Vector("Turf","Dirt","Long"),0),
    ("Which style usually settles near the back?",Vector("Front runner","End closer","Pace chaser"),1),
    ("What can reduce the risk of failing your next workout?",Vector("New shoes","A new gate","Rest"),2),
    ("Which line is shortest on a bend?",Vector("Inside","Outside","They are equal"),0),
    ("Your objective is top three. Which result qualifies?",Vector("Fourth","Third","Fifth"),1),
    ("Which stat helps you accelerate?",Vector("Stamina","Wit","Power"),2),
    ("What does learning a skill cost?",Vector("Skill points","Energy","HP"),0)
  )

  private[training] def matches(s: TrainingSession, layout: VenueLayout): Boolean =
    if s.mode == TrainingMode.Automatic then s.targets.isEmpty
    else
      // Bind physical marks only. Authored book names, answers and scores remain frozen.
      val expected = challenge(s.activity,s.seed,layout)._1
      s.targets.size == expected.size && s.targets.zip(expected).forall { (saved,mark) =>
        saved.action == mark.action && saved.start == mark.start && saved.finish == mark.finish &&
          saved.startId == mark.startId && saved.finishId == mark.finishId && saved.radius == mark.radius &&
          saved.books.map(b => b.shelfId -> b.shelf) == mark.books.map(b => b.shelfId -> b.shelf)
      }

  private[training] def challenge(kind: ActivityKind, seed: Long, layout: VenueLayout):
      (Vector[DrillTarget],Vector[Int]) =
    val rng = new Random(seed)
    val side = if rng.nextBoolean() then 1 else -1
    val targets = kind match
      case ActivityKind.Sprint =>
        val lane = layout.sprint
        def mark(i: Int) = FieldPoint(lane.marks(i).x,lane.marks(i).z + side*lane.offsets(i))
        Vector.tabulate(5) { i =>
          val jump = lane.hurdles.contains(lane.marks(i+1).id)
          DrillTarget(if jump then DrillAction.Hurdle else DrillAction.Run,
            mark(i),mark(i+1),if jump then lane.halfWidth else lane.motion.radius,if i == 0 then 2600 else 2070,
            if jump then "Clear the low hurdle" else "Run between the flags",Vector.empty,
            lane.marks(i).id,lane.marks(i+1).id)
        }
      case ActivityKind.Swimming =>
        val pool = layout.pool
        def mark(i: Int) = FieldPoint(pool.marks(i).x + side*pool.offsets(i),pool.marks(i).z)
        val splits = Vector(3150,3000,2650,4800,4110)
        Vector.tabulate(5) { i =>
          DrillTarget(DrillAction.Swim,mark(i),mark(i+1),pool.motion.radius,splits(i),
            if i == 3 then "Turn and swim back" else "Swim through the buoys",Vector.empty,
            pool.marks(i).id,pool.marks(i+1).id)
        }
      case ActivityKind.Cycling =>
        val loop = layout.cycle.marks.map(p => FieldPoint(p.x,p.z))
        val splits = Vector(3500,2360,3000,2810,3070)
        Vector.tabulate(5) { i =>
          DrillTarget(DrillAction.Ride,loop(i),loop(i+1),layout.cycle.motion.radius,splits(i),
            if i == 4 then "Ride through the finish" else "Ride through the ring",Vector.empty,
            layout.cycle.marks(i).id,layout.cycle.marks(i+1).id)
        }
      case ActivityKind.Football =>
        val west = layout.football
        val goal = west.goal
        val goals = rng.shuffle(west.zones)
        Vector.tabulate(5) { i =>
          val spot = west.spots(i)
          DrillTarget(DrillAction.Shoot,FieldPoint(spot.x,goal.z+(spot.z-goal.z)*side),
            FieldPoint(goal.x,goal.z+goals(i)),west.motion.radius,0,"Hit the highlighted zone",Vector.empty,
            spot.id,goal.id)
        }
      case ActivityKind.Study =>
        // The banks alternate, so the next answer always needs a walk down the aisle.
        val room = layout.library
        val library = room.shelves.map(p => FieldPoint(p.x,p.z)).grouped(3).toVector
        val quiz = rng.shuffle(questions).take(5).zipWithIndex.map { case ((prompt,choices,key), i) =>
          val bank = library(i%2)
          val books = rng.shuffle(choices).zip(bank).zipWithIndex.map { case ((title,point),j) =>
            StudyBook(title,point,room.shelves(i%2*3+j).id)
          }
          DrillTarget(DrillAction.Read,FieldPoint(room.aisleX,library(1-i%2)(1).z),
            FieldPoint(room.aisleX,bank(1).z),room.motion.radius,0,prompt,books,
            room.shelves((1-i%2)*3+1).id,books(1).shelfId) -> books.indexWhere(_.title == choices(key))
        }
        return quiz.unzip
    targets -> Vector.empty
