package services.npc.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.*
import services.career.objects.*
import services.npc.objects.*
import services.npc.utils.Decisions
import services.system.api.APIMessage

/** Build one stable set of destinations. Required entrants have priority over field fillers. */
final case class PlanNpcTurnMessage(data: Catalog, runners: Vector[RunnerRecord], trainee: RunnerId,
    turn: Int, seed: Long) extends APIMessage[Vector[NpcPlan]]:
  def plan(connection: Connection): IO[Vector[NpcPlan]] =
    IO(Decisions.plans(data,runners,trainee,turn,seed))
