package services.npc.objects

import services.catalog.objects.{ActivityKind, CourseId}

/** Internal action. Only the flat NpcPlan representation crosses protocol and save boundaries. */
private[npc] enum PlannedAction:
  case Rest
  case Train(activity: ActivityKind)
  case Race(courseId: CourseId)
