package services.catalog.utils

import cats.Eval
import scala.util.control.NonFatal

/** Insert only a lazy cell under the LRU lock. A late failure cannot remove its replacement. */
private[catalog] final class CatalogCache[K,V](limit: Int):
  private val entries = java.util.Collections.synchronizedMap(
    new java.util.LinkedHashMap[K,Eval[V]](16,0.75f,true):
      override def removeEldestEntry(e: java.util.Map.Entry[K,Eval[V]]): Boolean = size() > limit
  )

  private def read(key: K, cell: Eval[V]): V =
    try cell.value
    catch case NonFatal(error) =>
      entries.remove(key,cell)
      throw error

  private[catalog] def get(key: K): Option[V] = Option(entries.get(key)).map(read(key,_))

  private[catalog] def load(key: K)(build: => V): V =
    read(key,entries.computeIfAbsent(key,_ => Eval.later(build)))
