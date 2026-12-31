package services.skills

import services.career.objects.{RunnerId,RunnerRecord}
import services.catalog.CatalogFixture
import services.catalog.objects.ProfileId
import services.skills.objects.SkillBook
import services.skills.utils.Offers

class PriceSuite extends munit.FunSuite:
  test("the purchase and the quoted price follow the same hint, including upward rounding") {
    val data = CatalogFixture.current
    val profile = data.profiles(ProfileId(100101))
    val skill = profile.offers.head
    val runner = RunnerRecord(RunnerId(1),profile.characterId,profile.profileId,
      profile.stats,profile.aptitudes,100,100,Vector.empty)
    val book = SkillBook(profile.offers.tail,Map(skill -> 3))
    def buy(price: Int, quote: Int) =
      val tuned = data.copy(skills = data.skills.updated(skill,data.skills(skill).copy(cost = Some(price))))
      val shop = Offers.list(tuned,profile.profileId,book)
      assertEquals(shop.find(_.skillId == skill).get.cost,quote)
      Offers.purchase(tuned,runner,book)
    val expensive = buy(126,101)
    assertEquals(expensive.runner,runner)
    assertEquals(expensive.book,book)
    val affordable = buy(125,100)
    assertEquals(affordable.runner,runner.copy(points = 0))
    assertEquals(affordable.book,book.copy(learned = book.learned :+ skill))
  }
