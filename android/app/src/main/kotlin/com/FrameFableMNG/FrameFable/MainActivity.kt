package com.FrameFableMNG.FrameFable

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var payload: ByteArray? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "FrameFable/export").setMethodCallHandler { call, reply ->
            if (pending != null) {reply.error("busy","Picker in use",null);return@setMethodCallHandler}
            if (call.method=="pick"){
                pending=reply
                try {
                    startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type="image/*"
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                    }, 9212)
                } catch(e:Exception){pending=null;reply.error("picker","Cannot select images",null)}
            } else if(call.method=="read"){
                val uri=android.net.Uri.parse(call.argument<String>("uri")!!)
                Thread {
                    try {
                        val opts=android.graphics.BitmapFactory.Options().apply{inJustDecodeBounds=true;inSampleSize=1}
                        fun read(o:android.graphics.BitmapFactory.Options)=contentResolver.openInputStream(uri)?.use { android.graphics.BitmapFactory.decodeStream(it,null,o) }
                        read(opts)
                        require(opts.outWidth>0 && opts.outHeight>0)
                        while(maxOf(opts.outWidth,opts.outHeight)/opts.inSampleSize>3000)opts.inSampleSize*=2
                        opts.inJustDecodeBounds=false
                        val bmp=requireNotNull(read(opts))
                        val orientation=try{contentResolver.openInputStream(uri)?.use{android.media.ExifInterface(it).getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION,1)}}catch(_:Exception){1}
                        val matrix=android.graphics.Matrix().apply{
                            when(orientation){
                                2->setScale(-1f,1f)
                                3->setRotate(180f)
                                4->setScale(1f,-1f)
                                5->{setRotate(90f);postScale(-1f,1f)}
                                6->setRotate(90f)
                                7->{setRotate(270f);postScale(-1f,1f)}
                                8->setRotate(270f)
                            }
                        }
                        val upright=android.graphics.Bitmap.createBitmap(bmp,0,0,bmp.width,bmp.height,matrix,true)
                        if(upright!==bmp)bmp.recycle()
                        val bytes=java.io.ByteArrayOutputStream().use{ upright.compress(android.graphics.Bitmap.CompressFormat.PNG,100,it);it.toByteArray() }
                        upright.recycle()
                        runOnUiThread{reply.success(bytes)}
                    } catch(e:Exception){android.util.Log.w("FrameFable","Photo decoder: "+e.javaClass.simpleName);runOnUiThread{reply.error("read","Image unavailable",null)}}
                }.start()
            } else if(call.method=="forget"){
                try{contentResolver.releasePersistableUriPermission(android.net.Uri.parse(call.argument<String>("uri")!!),Intent.FLAG_GRANT_READ_URI_PERMISSION)}catch(_:Exception){}
                reply.success(null)
            } else if (call.method != "save") {
                reply.notImplemented()
            } else if (pending != null) {
                reply.error("busy", "Finish the previous export", null)
            } else {
                payload = call.argument<ByteArray>("bytes")
                pending = reply
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "image/png"
                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                }
                try {
                    startActivityForResult(intent, 9211)
                } catch (e: Exception) {
                    pending = null
                    payload = null
                    reply.error("picker", "Document picker unavailable", null)
                }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if(requestCode==9212){
            val reply=pending?:return
            pending=null
            val uri=data?.data
            if(resultCode!=Activity.RESULT_OK || uri==null){reply.success(null);return}
            try {
                contentResolver.takePersistableUriPermission(uri,Intent.FLAG_GRANT_READ_URI_PERMISSION)
                reply.success(uri.toString())
            } catch(e:Exception){reply.error("read","Select a local file",null)}
            return
        }
        if (requestCode != 9211) return
        val reply = pending ?: return
        val bytes = payload
        payload = null
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            reply.success(false)
            return
        }
        Thread {
            try {
                requireNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(bytes) }
                runOnUiThread { reply.success(true) }
            } catch (e: Exception) {
                runOnUiThread { reply.error("write", "Could not save file", null) }
            }
        }.start()
    }
}


