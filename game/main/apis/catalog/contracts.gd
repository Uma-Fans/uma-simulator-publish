# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "ActivityDefinition" : {
    "kind" : "ActivityKind",
    "facility" : "String",
    "base" : "Stats",
    "points" : "int",
    "energy" : "int"
  },
  "ActivityKind" : [
    "Sprint",
    "Swimming",
    "Cycling",
    "Football",
    "Study"
  ],
  "Aptitudes" : {
    "turf" : "Grade",
    "dirt" : "Grade",
    "sprint" : "Grade",
    "mile" : "Grade",
    "medium" : "Grade",
    "long" : "Grade",
    "frontRunner" : "Grade",
    "paceChaser" : "Grade",
    "lateSurger" : "Grade",
    "endCloser" : "Grade"
  },
  "CareerGoal" : {
    "turn" : "int",
    "courseId" : "int",
    "top" : "int",
    "stage" : "Stage"
  },
  "CatalogRequest" : {
    "catalogVersion" : "String"
  },
  "CoursePath" : {
    "courseId" : "int",
    "version" : "String",
    "width" : "float",
    "period" : "int",
    "points" : "[]CoursePoint"
  },
  "CoursePoint" : {
    "metres" : "float",
    "x" : "float",
    "y" : "float",
    "z" : "float",
    "yaw" : "float",
    "curvature" : "float",
    "surface" : "Surface"
  },
  "CourseRequest" : {
    "courseId" : "int",
    "catalogVersion" : "?String"
  },
  "CourseSummary" : {
    "courseId" : "int",
    "venue" : "String",
    "length" : "int",
    "surface" : "Surface",
    "direction" : "Direction",
    "distance" : "Distance",
    "pathVersion" : "String"
  },
  "Direction" : [
    "Right",
    "Left",
    "Straight"
  ],
  "Distance" : [
    "Sprint",
    "Mile",
    "Medium",
    "Long"
  ],
  "Grade" : [
    "S",
    "A",
    "B",
    "C",
    "D",
    "E",
    "F",
    "G"
  ],
  "ProfileList" : {
    "version" : "String",
    "profiles" : "[]StartingProfile",
    "activities" : "[]ActivityDefinition",
    "courses" : "[]CourseSummary",
    "skillNames" : "#String"
  },
  "Stage" : [
    "Qualifier",
    "Cup",
    "Classic",
    "Semifinal",
    "Final"
  ],
  "StartingProfile" : {
    "characterId" : "int",
    "profileId" : "int",
    "slug" : "String",
    "name" : "String",
    "stats" : "Stats",
    "growth" : "Stats",
    "aptitudes" : "Aptitudes",
    "offers" : "[]int",
    "uniqueVersions" : "[]int",
    "authored" : "bool"
  },
  "Stats" : {
    "speed" : "int",
    "stamina" : "int",
    "power" : "int",
    "guts" : "int",
    "wit" : "int"
  },
  "Style" : [
    "FrontRunner",
    "PaceChaser",
    "LateSurger",
    "EndCloser"
  ],
  "Surface" : [
    "Turf",
    "Dirt"
  ]
}
