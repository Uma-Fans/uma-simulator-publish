package services.system.utils

private[system] object Diagnostics:
  /** Class names only. Exception messages, SQL, request paths and stack details can contain player data. */
  private[system] def cause(error: Throwable): String =
    Iterator.iterate(error)(_.getCause).takeWhile(_ != null).take(4).map(_.getClass.getName).mkString(" <- ")
