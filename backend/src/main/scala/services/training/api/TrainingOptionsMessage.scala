package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.objects.Catalog
import services.career.objects.RunnerRecord
import services.training.objects.TrainingPreview
import services.training.utils.TrainingRewards
import services.system.api.APIMessage

final case class TrainingOptionsMessage(data: Catalog, trainee: RunnerRecord)
    extends APIMessage[Vector[TrainingPreview]]:
  def plan(connection: Connection): IO[Vector[TrainingPreview]] =
    IO(data.activities.map(d => TrainingRewards.standard(d,trainee,data.profiles(trainee.profileId))))
