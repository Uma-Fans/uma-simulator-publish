package services.training.utils

import services.training.objects.*
import services.catalog.objects.venues.VenueLayout
import services.system.api.RuleViolation

/** Verify bounded, ordered in-world traces. No client grade, stat delta, or hit flag is accepted.
  * Physics is local. Envelope checks catch impossible play but cannot attest a modified client.
  */
private[training] object Drills:
  private[training] val Version = 3

  private[training] def progress(s: TrainingSession): Int = s.priorGrades.size + s.samples.size

  /** Keep shape checks independent of the current speed and reach envelopes. Persisted
    * samples retain their original venue and never have to pass today's movement rules.
    */
  private[training] def validTrace(sample: DrillSample): Boolean =
    val path = sample.trace
    path.size >= 3 && path.size <= 48 && path.head.elapsedMs == 0 &&
      path.forall(p => p.x.isFinite && p.y.isFinite && p.z.isFinite) &&
      path.indices.drop(1).forall(i => path(i).elapsedMs > path(i-1).elapsedMs) &&
      sample.book.forall(p => p.x.isFinite && p.z.isFinite)

private[training] final class Drills(layout: VenueLayout):
  private val lane = layout.sprint
  private val pool = layout.pool
  private val road = layout.cycle
  private val goal = layout.football
  private val room = layout.library
  private val distanceTolerance = .045
  // The trace records the first post-collision tick over the mark. At full
  // pace this can be one 60 Hz step beyond the line, rounded to millimetres.
  private val sprintOverrun = math.max(lane.endTolerance, lane.motion.speed / 60 + 1.0 / layout.unitsPerMetre)

  private[training] def sameShelf(a: FieldPoint, b: FieldPoint): Boolean =
    def mm(metres: Double) = math.floor(metres*layout.unitsPerMetre + .5)
    val dx = mm(a.x) - mm(b.x)
    val dz = mm(a.z) - mm(b.z)
    dx*dx + dz*dz < room.markerToleranceMm.toDouble*room.markerToleranceMm

  // Shelf contact must select a single real book. All other motions end at the assigned mark.
  private[training] def objectId(t: DrillTarget, book: Option[FieldPoint]): Option[String] =
    if t.action != DrillAction.Read then Option.when(book.isEmpty)(t.finishId)
    else book.flatMap { point =>
      t.books.filter(b => sameShelf(b.shelf,point)) match
        case Vector(selected) => Some(selected.shelfId)
        case _ => None
    }

  private[training] def valid(s: TrainingSession, extra: Vector[DrillSample], now: Long): Boolean =
    if s.version != Drills.Version || s.layoutVersion != layout.version || s.mode != TrainingMode.Manual || Drills.progress(s) + extra.size > s.targets.size then false
    else
      val validNew = extra.indices.forall { i =>
        val target = s.targets(Drills.progress(s) + i)
        val sample = extra(i)
        objectId(target,sample.book).contains(sample.objectId) &&
          plausible(target,sample) && reached(target,sample)
      }
      validNew && s.samples.forall(Drills.validTrace) && (s.samples ++ extra).map(_.trace.last.elapsedMs.toLong).sum <= now - s.started + 200

  private def planar(p: DrillPoint, mark: FieldPoint): Double = math.hypot(p.x - mark.x,p.z - mark.z)

  private def plausible(t: DrillTarget, s: DrillSample): Boolean =
    val path = s.trace
    // A single Godot ground step can move a mounted rider vertically by MAX_RISE
    // on the kerb near the last ring, including a brief dip below the road plane.
    val motion = t.action match
      case DrillAction.Run | DrillAction.Hurdle => lane.motion
      case DrillAction.Swim => pool.motion
      case DrillAction.Ride => road.motion
      case DrillAction.Shoot => goal.motion
      case DrillAction.Read => room.motion
    Drills.validTrace(s) && path.last.elapsedMs >= 150 &&
      (s.book.isDefined == (t.action == DrillAction.Read)) &&
      path.forall(p => p.y >= motion.minY && p.y <= motion.maxY) &&
      path.zip(path.tail).forall { (a,b) =>
        val dt = (b.elapsedMs.toLong - a.elapsedMs) / 1000.0
        math.hypot(b.x-a.x,b.z-a.z) <= motion.speed*dt + distanceTolerance && math.abs(b.y-a.y) <= 6.5*dt + motion.step
      }

  private def reached(t: DrillTarget, sample: DrillSample): Boolean =
    val path = sample.trace
    val first = path.head
    val last = path.last
    t.action match
      case DrillAction.Run | DrillAction.Hurdle =>
        // Apply the rounding budget only once over the whole split as well
        // as checking each sample. A dense trace cannot bank extra distance.
        val distance = path.zip(path.tail).map((a,b) => math.hypot(b.x-a.x,b.z-a.z)).sum
        math.abs(first.x-t.start.x) <= lane.startTolerance &&
          last.x >= t.finish.x - lane.endTolerance && last.x <= t.finish.x + sprintOverrun &&
          path.init.forall(_.x <= t.finish.x + lane.endTolerance) &&
          path.forall(p => math.abs(p.z-lane.marks.head.z) <= lane.halfWidth + lane.lanePadding &&
            p.x >= t.start.x - lane.backstep) &&
          distance <= lane.motion.speed * last.elapsedMs / 1000.0 + distanceTolerance
      case DrillAction.Swim =>
        val b = pool.bounds
        planar(first,t.start) <= t.radius + pool.tolerance && planar(last,t.finish) <= t.radius + pool.tolerance &&
          path.forall(p => p.x > b.minX && p.x < b.maxX && p.z > b.minZ && p.z < b.maxZ)
      case DrillAction.Ride =>
        val b = road.bounds
        planar(first,t.start) <= t.radius + road.tolerance && planar(last,t.finish) <= t.radius + road.tolerance &&
          path.forall(p => p.x >= b.minX && p.x <= b.maxX && p.z >= b.minZ && p.z <= b.maxZ)
      case DrillAction.Shoot =>
        planar(first,t.start) <= goal.startTolerance && first.y < .3 &&
          (math.abs(last.x-t.finish.x) <= goal.endTolerance || last.elapsedMs >= 1850) &&
          path.exists(p => planar(p,t.start) >= .5)
      case DrillAction.Read =>
        sample.book.exists { volume =>
          val shelf = t.books.exists(b => sameShelf(b.shelf,volume))
          shelf && last.elapsedMs >= 3100 &&
            path.forall(p => p.x < volume.x && planar(p,volume) <= t.radius + room.reachPadding) &&
            path.exists(p => planar(p,volume) < room.contact)
        }

  private def grade(t: DrillTarget, s: DrillSample, answer: Option[Int]): Double =
    val finish = s.trace.lastOption.getOrElse(throw RuleViolation.incompatible("the saved workout trace"))
    val pace = ((t.parMs.toDouble / finish.elapsedMs - .35) / .65).max(0).min(1)
    t.action match
      case DrillAction.Run =>
        val error = math.abs(finish.z - t.finish.z)
        val aim = (1 - (error - t.radius * .60).max(0) / t.radius).max(0)
        .42 * pace + .58 * aim
      case DrillAction.Hurdle =>
        .35 * pace + (if finish.y >= lane.clearance then .65 else .0)
      case DrillAction.Swim | DrillAction.Ride =>
        // All these checkpoints require physical entry. Reward pace and a direct line.
        val direct = math.hypot(s.trace.head.x-finish.x,s.trace.head.z-finish.z)
        val distance = s.trace.zip(s.trace.tail).map((a,b) => math.hypot(b.x-a.x,b.z-a.z)).sum
        if !distance.isFinite || distance <= 0 then throw RuleViolation.incompatible("the saved workout distance")
        .8 * pace + .2 * (direct / distance).min(1)
      case DrillAction.Shoot =>
        val inside = finish.x <= t.finish.x && finish.x >= t.finish.x - goal.endTolerance &&
          math.abs(finish.z-goal.goal.z) <= goal.halfWidth && finish.y <= goal.height
        val error = math.abs(finish.z - t.finish.z)
        if !inside then 0 else if error <= t.radius then 1 else .45
      case DrillAction.Read =>
        val correct = t.books(answer.get).shelf
        if s.book.exists(b => sameShelf(b,correct)) then 1 else 0

  private[training] def grades(s: TrainingSession): Vector[Double] =
    s.priorGrades ++ s.samples.indices.map { i =>
      val slot = s.priorGrades.size + i
      grade(s.targets(slot),s.samples(i),s.answers.lift(slot))
    }

  private[training] def report(s: TrainingSession): TrainingReport =
    val partners = s.participants.tail
    s.mode match
      case TrainingMode.Automatic => TrainingReport(s.mode,.5,partners,None)
      case TrainingMode.Manual =>
        require(Drills.progress(s) == s.targets.size && s.targets.nonEmpty)
        val achieved = grades(s)
        val splits = s.targets.indices.map { i =>
          val elapsed = s.samples.lift(i - s.priorGrades.size).map(_.trace.last.elapsedMs)
          TrainingSplit(s.targets(i).action,elapsed,achieved(i))
        }.toVector
        TrainingReport(s.mode,achieved.sum / s.targets.size,partners,Some(splits))
