package services.system

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import fs2.Stream
import org.http4s.websocket.WebSocketFrame
import org.http4s.websocket.WebSocketFrame.{Binary,Close,Continuation,Text}
import scodec.bits.ByteVector
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.utils.ControlMessages

class ControlMessagesSuite extends munit.FunSuite:
  private def read(frames: WebSocketFrame*) =
    ControlMessages.read(Stream.emits(frames).covary[IO],false).compile.toList.unsafeRunSync()

  test("decode full UTF-8 messages, even when a multibyte character crosses a frame boundary") {
    val json = ByteVector.encodeUtf8("\"走\"").toOption.get
    val frames = Seq(Text(json.take(2),false),Continuation(json.drop(2),true),Text("{}"))
    assertEquals(read(frames*).map(_.noSpaces),List("\"走\"","{}"))
    assert(read(Text("1",false),Close(),Text("2")).isEmpty)
  }

  test("reject invalid UTF-8, mixed types, out-of-sequence fragments and oversized aggregates") {
    val more = Text(" ",false)
    val end = Continuation(ByteVector.empty,true)
    val invalid = List(Seq(Text(ByteVector(34,-1,34))),Seq(end),Seq(Binary(ByteVector(1))),
      Seq(more,Text("{}")),Seq(more,Binary(ByteVector(1))),Seq(Text(" " * 513)),
      Seq(Text(" " * 512,false),Continuation(ByteVector(1),false)))
    invalid.foreach { frames =>
      assertEquals(intercept[RuleViolation](read(frames*)).code,ErrorCode.BadRequest)
    }
  }
