package services.system

import io.circe.Json
import services.system.routes.PublicApi
import services.system.objects.Wire

/** Check the actual serialized tree, including nested records and enum spellings, against what
  * the Godot client consumes. A stale inlined mirror must fail even if both generated files agree.
  */
object ContractCheck:
  def call(name: String, request: Json, response: Json): Unit =
    val route = PublicApi.byName(name)
    route.request.foreach(validate(_,request,name+".request"))
    validate(route.response,response,name+".response")

  def validate(shape: Wire, json: Json, path: String): Unit =
    shape match
      case scalar: Wire.Scalar => require(Wire.accepts(scalar,json),path)
      case Wire.Optional(nested) => if !json.isNull then validate(nested,json,path)
      case Wire.Sequence(nested) =>
        json.asArray.getOrElse(sys.error(path)).foreach(validate(nested,_,path+"[]"))
      case bounded: Wire.Bounded => require(Wire.accepts(bounded,json),path)
      case Wire.Dictionary(nested,key) =>
        require(json.asObject.exists(_.keys.forall(key.accepts)),path)
        json.asObject.getOrElse(sys.error(path)).values.foreach(validate(nested,_,path+"{}"))
      case Wire.Enumeration(_,labels) => require(json.asString.exists(labels.contains),path)
      case Wire.Record(_,fields) =>
        val obj = json.asObject.getOrElse(sys.error(path))
        val expected = fields.map(_._1).toSet
        require(obj.keys.toSet == expected,s"$path keys ${obj.keys.toSet} differ from $expected")
        fields.foreach((key,nested) => validate(nested,obj(key).get,path+"."+key))
