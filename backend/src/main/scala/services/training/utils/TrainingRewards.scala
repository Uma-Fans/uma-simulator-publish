package services.training.utils

import services.catalog.objects.*
import services.career.objects.*
import scala.util.hashing.MurmurHash3
import services.training.objects.{Friendship,TrainingPreview,TrainingSession}

private[training] object TrainingRewards:
  private[training] val zero: Stats = Stats(0,0,0,0,0)

  private[training] def risk(energy: Int, kind: ActivityKind): Int =
    val deficit = (55 - energy).max(0)
    ((deficit * deficit / 32) / (if kind == ActivityKind.Study then 3 else 1)).min(95)

  private[training] def bonus(bonds: Vector[Int]): Double =
    1 + bonds.map(b => b / 400.0).sum.min(.50)

  private def zip(a: Stats, b: Stats)(f: (Int,Int) => Int): Stats =
    Stats(f(a.speed,b.speed), f(a.stamina,b.stamina), f(a.power,b.power), f(a.guts,b.guts), f(a.wit,b.wit))

  private[training] def standard(d: ActivityDefinition, r: RunnerRecord, profile: StartingProfile,
      scale: Double = 1): TrainingPreview =
    val growth = zip(d.base,profile.growth)((amount, rate) => math.round(amount * (1 + rate / 100.0) * scale).toInt)
    TrainingPreview(d.kind, risk(r.energy,d.kind), growth, math.round(d.points * scale).toInt, d.energy)

  private[training] def applyResult(r: RunnerRecord, outcome: ActionResult): RunnerRecord =
    r.copy(stats = zip(r.stats,outcome.gains)(_ + _),
      energy = (r.energy + outcome.energy).max(0).min(100), points = r.points + outcome.points)

  private[training] def workout(data: Catalog, career: Career, session: Option[TrainingSession], score: Double,
      r: RunnerRecord, kind: ActivityKind, bonds: Vector[Friendship]): ActionResult =
    val defn = data.activities.find(_.kind == kind).get
    val performance = if r.runnerId == career.trainee then .7 + .6 * score else 1.0
    val scale = performance * bonus(bonds.map(_.level))
    val reward = standard(defn,r,data.profiles(r.profileId),scale)
    val group = session.filter(_.participants.contains(r.runnerId))
    val seed = group.fold(career.seed)(_.seed)
    val risk = group.fold(reward.risk)(_.risks(r.runnerId))
    val roll = Math.floorMod(MurmurHash3.stringHash(s"$seed/${career.turn}/${r.runnerId.value}/fatigue"),100)
    val success = roll >= risk
    val energy = (r.energy + defn.energy).min(100).max(0) - r.energy
    ActionResult(r.runnerId,ActionKind.Train,Some(kind),success,
      if success then reward.standard else zero,
      if success then reward.points else 0,energy,Vector.empty,None)
