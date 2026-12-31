package services.catalog.utils

import io.circe.parser.decode
import java.nio.charset.StandardCharsets.UTF_8
import scala.util.Using
import services.catalog.objects.venues.*

private[catalog] object VenueLoader:
  private[catalog] lazy val source = Using.resource(getClass.getResourceAsStream("/campus-venues.json"))(
    stream => String(stream.readAllBytes(),UTF_8))
  private[catalog] lazy val catalog: VenueCatalog = validate(decode[VenueCatalog](source).fold(throw _,identity))

  private[catalog] def validate(input: VenueCatalog): VenueCatalog =
    require(input.layouts.contains(1) && input.layouts.contains(input.current),"Missing baseline or current venues")
    input.layouts.foreach { (version,layout) =>
      require(version == layout.version && version > 0 && layout.units == "metres" &&
        layout.frame == "Godot world XZ, Y up" && layout.unitsPerMetre == 1000,"Invalid venue coordinates")
      val VenueLayout(_,_,_,scale,s,p,c,f,b) = layout
      val marks = s.marks ++ p.marks ++ c.marks ++ f.spots ++ b.shelves ++
        Vector(s.entrance,p.entrance,p.basin,p.edge,f.entrance,f.goal,f.ball,b.entrance)
      require(marks.map(_.id).distinct.size == marks.size && marks.forall(m =>
        m.id.matches("[A-Za-z0-9.]+") && Vector(m.x,m.y,m.z).forall(n => n.isFinite && math.abs(n) <= 1000)),
        "Invalid or duplicate venue mark")
      val limits = Vector(s.motion,p.motion,c.motion,f.motion,b.motion)
      require(limits.forall(a => a.radius > 0 && a.minY < a.maxY && a.speed > 0 && a.step > 0))
      require(s.marks.size == 6 && s.offsets.size == 6 && s.offsets.forall(x => math.abs(x) < s.halfWidth) &&
        s.marks.zip(s.marks.tail).forall((a,b) => b.x > a.x && a.z == b.z) &&
        s.hurdles.distinct.size == 2 && s.hurdles.forall(id => s.marks.tail.exists(_.id == id)))
      def inside(bounds: VenueBounds, m: VenueMark, dx: Double): Boolean =
        m.x + dx > bounds.minX && m.x + dx < bounds.maxX && m.z > bounds.minZ && m.z < bounds.maxZ
      require(p.marks.size == 6 && p.offsets.size == 6 && p.marks.zip(p.offsets).forall((m,x) =>
        inside(p.bounds,m,x) && inside(p.bounds,m,-x)),"Invalid pool course")
      require(c.marks.size == 6 && c.marks.forall(inside(c.bounds,_,0)) &&
        c.marks.map(m => m.x -> m.z).distinct.size == c.marks.size,"Invalid cycle gates")
      require(f.spots.size == 5 && f.spots.forall(_.x > f.goal.x) && f.zones.size == 5 &&
        f.zones.forall(z => math.abs(z) + f.motion.radius < f.halfWidth),"Invalid goal")
      require(b.shelves.size == 6 && b.markerToleranceMm > 0 && b.heightTolerance > 0 &&
        b.shelves.combinations(2).forall { pair =>
          val a = pair.head
          val z = pair.last
          math.hypot(a.x-z.x,a.z-z.z)*scale > 2*b.markerToleranceMm
        },"Ambiguous shelf identity")
    }
    input
