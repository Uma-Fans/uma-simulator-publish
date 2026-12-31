package services.system.objects

import io.circe.Json
import scala.compiletime.{constValue, constValueTuple, erasedValue, summonInline}
import scala.deriving.Mirror
import scala.quoted.{Expr, Quotes, Type}

/** The registry and Godot generator see the same public product types.
  * Only types with an explicit scalar format flatten their representation. No database or session types leak out.
  */
enum Wire:
  case Scalar(kind: String)
  case Optional(element: Wire)
  case Sequence(element: Wire)
  case Dictionary(element: Wire, key: Wire.Key = Wire.Key.Text)
  case Bounded(element: Wire, range: Wire.Bounds)
  case Enumeration(name: String, labels: List[String])
  case Record(name: String, fields: List[(String, Wire)])

object Wire:
  enum Key:
    case Text, Int32
    def accepts(key: String): Boolean = this match
      case Text => true
      case Int32 => key.toIntOption.exists(_.toString == key)

  final case class Bounds(min: Int, max: Int):
    def contains(value: Double): Boolean = value >= min && value <= max

  val MaxInputItems = 100

  /** Public input shapes are bounded before invoking the typed Circe decoder. */
  def accepts(wire: Wire, value: Json): Boolean = wire match
    case Scalar("int") => value.asNumber.flatMap(_.toInt).isDefined
    case Scalar("int53") => value.asNumber.flatMap(_.toLong).exists(n => n >= -9007199254740991L && n <= 9007199254740991L)
    case Scalar("float") => value.asNumber.exists(_.toDouble.isFinite)
    case Scalar("bool") => value.isBoolean
    case Scalar("String") => value.isString
    case Scalar(_) => false
    case Enumeration(_,labels) => value.asString.exists(s => labels.exists(_.equalsIgnoreCase(s)))
    case Optional(item) => value.isNull || accepts(item,value)
    case Sequence(item) => value.asArray.exists(xs => xs.size <= MaxInputItems && xs.forall(accepts(item,_)))
    case Bounded(element,range) => accepts(element,value) && value.asNumber.exists(n => range.contains(n.toDouble))
    case Dictionary(item,key) => value.asObject.exists(m =>
      m.size <= MaxInputItems && m.keys.forall(key.accepts) && m.values.forall(accepts(item,_)))
    case Record(_,fields) =>
      value.asObject.exists { obj =>
        obj.keys.forall(key => fields.exists(_._1 == key)) && fields.forall { (key,shape) =>
          obj(key).fold(shape.isInstanceOf[Optional])(accepts(shape,_))
        }
      }

  /** Each public DTO owns one derived descriptor. A parent's constructor reads the
    * child descriptors, so changing a nested field does not require reinlining its consumers.
    */
  final class Format[A](val wire: Wire)

  def of[A](using format: Format[A]): Wire = format.wire

  object Format:
    given Format[String] = Format(Scalar("String"))
    given Format[Int] = Format(Scalar("int"))
    given Format[Long] = Format(Scalar("int53"))
    given Format[Boolean] = Format(Scalar("bool"))
    given Format[Double] = Format(Scalar("float"))
    given [A: Format]: Format[Option[A]] = Format(Optional(of[A]))
    given [A: Format]: Format[Vector[A]] = Format(Sequence(of[A]))
    given [A: Format]: Format[List[A]] = Format(Sequence(of[A]))
    given [K: Format,A: Format]: Format[Map[K,A]] = of[K] match
      case Scalar("int") => Format(Dictionary(of[A], Key.Int32))
      case Scalar("String") => Format(Dictionary(of[A], Key.Text))
      case other => throw IllegalArgumentException(s"Unsupported JSON key: $other")

    def bounded[A](format: Format[A], limits: Map[String,Bounds]): Format[A] = format.wire match
      case Record(name,fields) =>
        require(limits.keySet.subsetOf(fields.map(_._1).toSet))
        Format(Record(name,fields.map((k,v) => k -> limits.get(k).fold(v)(Bounded(v,_)))))
      case _ => throw IllegalArgumentException("Bounds require a record")

    // Mirror labels alone cannot distinguish a string enum from a payload-carrying sum.
    private def validateEnum[A: Type](using q: Quotes): Expr[Unit] =
      import q.reflect.*
      val cases = TypeRepr.of[A].typeSymbol.children
      if cases.isEmpty || cases.exists(c => c.isType && !c.flags.is(Flags.Module)) then
        report.errorAndAbort("Wire enums must contain only singleton cases. Define a record codec for payloads.")
      '{ () }

    inline def requireSingletons[A]: Unit = ${ validateEnum[A] }

    inline def derived[A](using mirror: Mirror.Of[A]): Format[A] =
      val name = constValue[mirror.MirroredLabel]
      val labels = constValueTuple[mirror.MirroredElemLabels].productIterator.map(_.toString).toList
      inline mirror match
        case product: Mirror.ProductOf[A] =>
          val fields = members[product.MirroredElemTypes]
          Format(Record(name,labels.zip(fields)))
        case sum: Mirror.SumOf[A] =>
          requireSingletons[A]
          Format(Enumeration(name,labels))

    inline def members[T <: Tuple]: List[Wire] = inline erasedValue[T] match
      case _: EmptyTuple => Nil
      case _: (head *: tail) => summonInline[Format[head]].wire :: members[tail]
