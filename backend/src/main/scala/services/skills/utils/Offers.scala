package services.skills.utils

import services.career.objects.RunnerRecord
import services.catalog.objects.*
import services.skills.objects.apiTypes.PurchaseResult
import services.skills.objects.*

private[skills] object Offers:
  private[skills] def list(data: Catalog, profileId: ProfileId, book: SkillBook): Vector[SkillOffer] =
    val profile = data.profiles(profileId)
    val unique = profile.uniqueVersions.lastOption
    val ids = (unique.toVector ++ profile.offers ++ book.hints.keys.toVector.sortBy(_.value) ++ book.learned).distinct
    ids.map { id =>
      val skill = data.skills(id)
      val hint = book.hints.getOrElse(id, 0)
      val discount = ((hint - 1).max(0) * 10).min(40)
      val price = skill.cost.fold(0)(v => (v * (100 - discount) + 99) / 100)
      SkillOffer(id, skill.name, price, hint, book.learned.contains(id), unique.contains(id), skill.description)
    }

  private[skills] def purchase(data: Catalog, runner: RunnerRecord, book: SkillBook): PurchaseResult =
    val affordable = list(data, runner.profileId, book).filter(s =>
      !s.learned && !s.exclusive && s.cost > 0 && s.cost <= runner.points)
    affordable.sortBy(s => (s.cost, s.skillId.value)).headOption match
      case Some(s) => PurchaseResult(runner.copy(points = runner.points - s.cost),book.copy(learned = book.learned :+ s.skillId))
      case None => PurchaseResult(runner,book)

  private[skills] def share(data: Catalog, learner: SkillBook, teacher: SkillBook): SkillBook =
    val eligible = teacher.learned.filter(id => data.skills(id).cost.isDefined &&
      !learner.learned.contains(id) && learner.hints.getOrElse(id,0) < 5)
    eligible.sortBy(id => (learner.hints.getOrElse(id,0), id.value)).headOption match
      case None => learner
      case Some(id) => learner.copy(hints = learner.hints.updated(id, learner.hints.getOrElse(id,0) + 1))
