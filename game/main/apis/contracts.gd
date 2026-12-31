# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const PROTOCOL := 3
const MAX_INPUT_ITEMS := 100
const INT_MAP_KEYS := ["ProfileList.skillNames","SkillBook.hints"]

const Account := preload("res://game/main/apis/account/contracts.gd")
const Career := preload("res://game/main/apis/career/contracts.gd")
const Catalog := preload("res://game/main/apis/catalog/contracts.gd")
const Npc := preload("res://game/main/apis/npc/contracts.gd")
const Race := preload("res://game/main/apis/race/contracts.gd")
const Skills := preload("res://game/main/apis/skills/contracts.gd")
const System := preload("res://game/main/apis/system/contracts.gd")
const Training := preload("res://game/main/apis/training/contracts.gd")

const TYPES = {
	"SignInRequest": Account.TYPES.SignInRequest,
	"SignInResponse": Account.TYPES.SignInResponse,
	"SignOutResponse": Account.TYPES.SignOutResponse,
	"ActionKind": Career.TYPES.ActionKind,
	"ActionResult": Career.TYPES.ActionResult,
	"CareerCommand": Career.TYPES.CareerCommand,
	"CareerList": Career.TYPES.CareerList,
	"CareerRequest": Career.TYPES.CareerRequest,
	"CareerStatus": Career.TYPES.CareerStatus,
	"CareerSummary": Career.TYPES.CareerSummary,
	"CareerView": Career.TYPES.CareerView,
	"GoalProgress": Career.TYPES.GoalProgress,
	"RetryRequest": Career.TYPES.RetryRequest,
	"RunnerRecord": Career.TYPES.RunnerRecord,
	"RunnerState": Career.TYPES.RunnerState,
	"StartCareerRequest": Career.TYPES.StartCareerRequest,
	"TurnResult": Career.TYPES.TurnResult,
	"ActivityDefinition": Catalog.TYPES.ActivityDefinition,
	"ActivityKind": Catalog.TYPES.ActivityKind,
	"Aptitudes": Catalog.TYPES.Aptitudes,
	"CareerGoal": Catalog.TYPES.CareerGoal,
	"CatalogRequest": Catalog.TYPES.CatalogRequest,
	"CoursePath": Catalog.TYPES.CoursePath,
	"CoursePoint": Catalog.TYPES.CoursePoint,
	"CourseRequest": Catalog.TYPES.CourseRequest,
	"CourseSummary": Catalog.TYPES.CourseSummary,
	"Direction": Catalog.TYPES.Direction,
	"Distance": Catalog.TYPES.Distance,
	"Grade": Catalog.TYPES.Grade,
	"ProfileList": Catalog.TYPES.ProfileList,
	"Stage": Catalog.TYPES.Stage,
	"StartingProfile": Catalog.TYPES.StartingProfile,
	"Stats": Catalog.TYPES.Stats,
	"Style": Catalog.TYPES.Style,
	"Surface": Catalog.TYPES.Surface,
	"DecisionReason": Npc.TYPES.DecisionReason,
	"InvitationDecision": Npc.TYPES.InvitationDecision,
	"InvitationRequest": Npc.TYPES.InvitationRequest,
	"NpcPlan": Npc.TYPES.NpcPlan,
	"AcceptLossRequest": Race.TYPES.AcceptLossRequest,
	"AttemptStatus": Race.TYPES.AttemptStatus,
	"Condition": Race.TYPES.Condition,
	"Finish": Race.TYPES.Finish,
	"Phase": Race.TYPES.Phase,
	"RaceAttemptView": Race.TYPES.RaceAttemptView,
	"RaceEntry": Race.TYPES.RaceEntry,
	"RaceHistoryRequest": Race.TYPES.RaceHistoryRequest,
	"RaceInput": Race.TYPES.RaceInput,
	"RaceResult": Race.TYPES.RaceResult,
	"RaceReview": Race.TYPES.RaceReview,
	"RaceSnapshot": Race.TYPES.RaceSnapshot,
	"ReviewList": Race.TYPES.ReviewList,
	"RunnerSnapshot": Race.TYPES.RunnerSnapshot,
	"StartRaceRequest": Race.TYPES.StartRaceRequest,
	"LearnSkillRequest": Skills.TYPES.LearnSkillRequest,
	"LearnSkillResponse": Skills.TYPES.LearnSkillResponse,
	"SkillBook": Skills.TYPES.SkillBook,
	"SkillOffer": Skills.TYPES.SkillOffer,
	"ApiError": System.TYPES.ApiError,
	"ErrorCode": System.TYPES.ErrorCode,
	"BeginTrainingRequest": Training.TYPES.BeginTrainingRequest,
	"CheckpointRequest": Training.TYPES.CheckpointRequest,
	"CompleteTrainingRequest": Training.TYPES.CompleteTrainingRequest,
	"CompleteTrainingResponse": Training.TYPES.CompleteTrainingResponse,
	"DrillAction": Training.TYPES.DrillAction,
	"DrillPoint": Training.TYPES.DrillPoint,
	"DrillSample": Training.TYPES.DrillSample,
	"DrillTarget": Training.TYPES.DrillTarget,
	"FieldPoint": Training.TYPES.FieldPoint,
	"StudyBook": Training.TYPES.StudyBook,
	"TrainingMode": Training.TYPES.TrainingMode,
	"TrainingPreview": Training.TYPES.TrainingPreview,
	"TrainingReport": Training.TYPES.TrainingReport,
	"TrainingSessionView": Training.TYPES.TrainingSessionView,
	"TrainingSplit": Training.TYPES.TrainingSplit,
}
