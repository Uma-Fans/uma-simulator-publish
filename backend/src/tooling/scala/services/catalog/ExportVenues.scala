package services.catalog

import java.nio.file.{Files,Path}
import services.catalog.utils.VenueLoader

/** A script resource works in both imported projects and packed desktop games. */
object ExportVenues:
  def main(args: Array[String]): Unit =
    val catalog = VenueLoader.catalog
    val path = Path.of(args.head)
    val text = "# Generated from campus-venues.json by sbt generateApi.\nextends RefCounted\n\n" +
      "const DATA := " + VenueLoader.source.replace("\r\n","\n").trim + "\n" +
      "const CURRENT: Dictionary = DATA.layouts[\"" + catalog.current + "\"]\n"
    val matches = Files.exists(path) && Files.readString(path).replace("\r\n","\n") == text
    if args.contains("--check") then
      require(matches && Files.isRegularFile(Path.of(path.toString + ".uid")),"Stale venue data or missing Godot UID")
    else if !matches then
      Files.createDirectories(path.getParent)
      Files.writeString(path,text)
    println(s"Validated campus layout ${catalog.current}")
