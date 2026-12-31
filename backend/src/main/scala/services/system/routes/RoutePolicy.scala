package services.system.routes

/** This closed set controls database lifetime, identity conversion and the generated retry flag. */
enum RoutePolicy(val authenticated: Boolean, val receipt: Boolean):
  case Cached extends RoutePolicy(false,false)
  case PublicRead extends RoutePolicy(false,false)
  case OwnedRead extends RoutePolicy(true,false)
  case Exchange extends RoutePolicy(false,false)
  case EndSession extends RoutePolicy(true,false)
  case Command extends RoutePolicy(true,true)
  case Staged extends RoutePolicy(true,true)
