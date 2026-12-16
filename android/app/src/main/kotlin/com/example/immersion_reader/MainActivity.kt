package com.immersionkit.immersion_reader

import android.content.pm.PackageManager
import android.os.Build
import com.ichi2.anki.api.AddContentApi
import com.ichi2.anki.FlashCardsContract.Note
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val permissionCode = 4817
    private var pending: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "immersion_reader/anki")
        channel?.setMethodCallHandler(::handle)
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        pending?.error("unavailable", null, null)
        pending = null
        worker.shutdown()
        super.cleanUpFlutterEngine(engine)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (packageManager.resolveContentProvider("com.ichi2.anki.flashcards", 0) == null) {
            return result.error("missing", null, null)
        }
        val permission = AddContentApi.READ_WRITE_PERMISSION
        if (Build.VERSION.SDK_INT >= 23 && checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            if (pending != null || call.method != "decks") return result.error("permission", null, null)
            pending = result
            requestPermissions(arrayOf(permission), permissionCode)
            return
        }
        execute(call, result)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        if (code != permissionCode) return super.onRequestPermissionsResult(code, permissions, grants)
        val result = pending ?: return
        pending = null
        if (grants.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            execute(MethodCall("decks", null), result)
        } else result.error("permission", null, null)
    }

    private fun execute(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            try {
                val api = AddContentApi(applicationContext)
                val decks = checkNotNull(api.deckList)
                when (call.method) {
                    "decks" -> result.success(decks)
                    "add" -> {
                        val id = requireNotNull(call.argument<Number>("deck")).toLong()
                        if (!decks.containsKey(id)) return@execute result.error("deck", null, null)
                        val fields = requireNotNull(call.argument<List<String>>("fields")).toTypedArray()
                        if (call.argument<Boolean>("ignoreExisting") != false) {
                            val exists = try {
                                japaneseExists(api, id, fields.first())
                            } catch (e: SecurityException) {
                                throw e
                            } catch (e: Exception) {
                                return@execute result.error("check", null, null)
                            }
                            if (exists) return@execute result.success("duplicate")
                        }
                        val model = modelId(api, id)
                        checkNotNull(api.addNote(model, id, fields, setOf("ImmersionReader")))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: SecurityException) {
                result.error("permission", null, null)
            } catch (e: Exception) {
                result.error("unavailable", null, null)
            }
        }
    }

    // Search all note types, including Takoboto, even if Japanese isn't field 0.
    // Anki search supports wildcards, so verify the actual stored value too.
    private fun japaneseExists(api: AddContentApi, deck: Long, japanese: String): Boolean {
        val escaped = japanese.replace("\\", "\\\\").replace("\"", "\\\"")
        // did: matches the exact deck, whereas deck: includes its subdecks.
        // AnkiDroid's notes endpoint returns null when the search has no hits.
        val cursor = contentResolver.query(
            Note.CONTENT_URI, arrayOf(Note.MID, Note.FLDS),
            "did:$deck \"Japanese:$escaped\"", null, null
        ) ?: return false
        cursor.use {
            val mid = it.getColumnIndexOrThrow(Note.MID)
            val fields = it.getColumnIndexOrThrow(Note.FLDS)
            val indexes = mutableMapOf<Long, Int>()
            while (it.moveToNext()) {
                val model = it.getLong(mid)
                val index = indexes.getOrPut(model) {
                    checkNotNull(api.getFieldList(model)).indexOf("Japanese")
                }
                if (index >= 0 && it.getString(fields).split('\u001f').getOrNull(index) == japanese) {
                    return true
                }
            }
        }
        return false
    }

    private fun modelId(api: AddContentApi, deck: Long): Long {
        // A separate model keeps existing Takoboto and single-card notes intact.
        val name = "Immersion Reader – Takoboto (both directions)"
        val fields = arrayOf("Japanese", "Reading", "Meaning", "Sentence", "SentenceMeaning", "Note", "Link")
        val existing = checkNotNull(api.modelList).entries.firstOrNull { it.value == name }
        if (existing != null) {
            check(fields.contentEquals(api.getFieldList(existing.key)))
            return existing.key
        }
        fun template(file: String) = assets.open("anki/$file").bufferedReader().use { it.readText() }
        val answer = template("answer.html")
        val japanese = """<div class="smallEnglish">{{furigana:Reading}}</div>
            <div class="japanese">{{Japanese}}</div>"""
        return checkNotNull(api.addNewCustomModel(
            name, fields, arrayOf("Japanese to meaning", "Meaning to Japanese"),
            arrayOf(template("front.html"), """<div class="english">{{Meaning}}</div>"""),
            arrayOf(
                answer.replace("<!-- answer -->", "{{Meaning}}"),
                answer.replace("<!-- answer -->", japanese)
            ),
            template("card.css"), deck, 0
        ))
    }
}
