package services.account.utils

import java.security.{MessageDigest, SecureRandom}
import java.nio.charset.StandardCharsets.UTF_8
import java.util.HexFormat
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

private[account] object Credentials:
  private val random = new SecureRandom()
  private val hex = HexFormat.of()

  private[account] def token(): String =
    val bytes = new Array[Byte](32)
    random.nextBytes(bytes)
    hex.formatHex(bytes)

  private[account] def hash(token: String): String =
    hex.formatHex(MessageDigest.getInstance("SHA-256").digest(token.getBytes(UTF_8)))

  private[account] def derive(secret: String, salt: String): String =
    val spec = new PBEKeySpec(secret.toCharArray, hex.parseHex(salt), 600000, 256)
    try hex.formatHex(SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded)
    finally spec.clearPassword()

  private[account] def equal(a: String, b: String): Boolean =
    MessageDigest.isEqual(a.getBytes(UTF_8), b.getBytes(UTF_8))
