package com.halla2222.halla2;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.provider.CalendarContract;
import android.view.WindowInsets;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;
import androidx.webkit.WebViewAssetLoader;
import androidx.webkit.WebViewClientCompat;
import androidx.webkit.WebViewCompat;
import androidx.webkit.WebViewFeature;
import java.time.Instant;
import java.util.Collections;
import org.json.JSONObject;

public final class MainActivity extends Activity {
    private static final String ORIGIN = "https://appassets.androidplatform.net";
    private static final String ENTRY = ORIGIN + "/assets/web/index.html";
    private static final int PICK_PHOTO = 410;
    private WebView view;
    private ValueCallback<Uri[]> photo;
    private SessionVault sessions;

    @Override
    public void onCreate(Bundle state) {
        super.onCreate(state);
        sessions = new SessionVault(this);
        view = new WebView(this);
        view.setBackgroundColor(Color.rgb(248, 245, 237));
        view.setOnApplyWindowInsetsListener((root, insets) -> {
            if (android.os.Build.VERSION.SDK_INT >= 30) {
                var edges = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                root.setPadding(edges.left, edges.top, edges.right, edges.bottom);
            } else {
                root.setPadding(insets.getSystemWindowInsetLeft(), insets.getSystemWindowInsetTop(),
                        insets.getSystemWindowInsetRight(), insets.getSystemWindowInsetBottom());
            }
            return insets;
        });
        var settings = view.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        var loader = new WebViewAssetLoader.Builder()
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this)).build();
        view.setWebViewClient(new WebViewClientCompat() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView web, WebResourceRequest request) {
                return loader.shouldInterceptRequest(request.getUrl());
            }
            @Override public boolean shouldOverrideUrlLoading(WebView web, WebResourceRequest request) {
                return !ENTRY.equals(request.getUrl().toString());
            }
        });
        view.setWebChromeClient(new WebChromeClient() {
            @Override public boolean onShowFileChooser(WebView web, ValueCallback<Uri[]> callback, FileChooserParams params) {
                if (!ENTRY.equals(web.getUrl())) return false;
                if (photo != null) photo.onReceiveValue(null);
                photo = callback;
                Intent picker = new Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE);
                try {
                    startActivityForResult(picker, PICK_PHOTO);
                } catch (android.content.ActivityNotFoundException e) {
                    photo.onReceiveValue(null);
                    photo = null;
                }
                return true;
            }
        });
        if (WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
            WebViewCompat.addWebMessageListener(view, "HallaAndroid", Collections.singleton(ORIGIN),
                (web, message, origin, mainFrame, proxy) -> {
                    if (!mainFrame) return;
                    var reply = new JSONObject();
                    try {
                        var payload = new JSONObject(message.getData());
                        reply.put("id", payload.getInt("id"));
                        try {
                            reply.put("result", handle(payload));
                        } catch (Exception e) {
                            reply.put("error", "Android could not complete the request.");
                        }
                        proxy.postMessage(reply.toString());
                    } catch (org.json.JSONException ignored) {
                        // Ignore a request without a valid response ID.
                    }
                });
        }
        setContentView(view);
        view.loadUrl(ENTRY);
    }

    private Object handle(JSONObject payload) throws Exception {
        return switch (payload.getString("op")) {
            case "sessionGet" -> sessions.read();
            case "sessionSet" -> {
                String value = payload.getString("value");
                if (value.length() > 65536) throw new IllegalArgumentException();
                sessions.save(value);
                yield true;
            }
            case "calendar" -> {
                long start = Instant.parse(payload.getString("start")).toEpochMilli();
                int minutes = payload.getInt("minutes");
                if (minutes < 1 || minutes > 60) throw new IllegalArgumentException();
                startActivity(new Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI)
                        .putExtra(CalendarContract.Events.TITLE, payload.getString("title"))
                        .putExtra(CalendarContract.Events.EVENT_LOCATION, payload.optString("location"))
                        .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, start)
                        .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, start + minutes * 60000L));
                yield true;
            }
            default -> throw new IllegalArgumentException();
        };
    }

    @Override protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != PICK_PHOTO || photo == null) return;
        var result = WebChromeClient.FileChooserParams.parseResult(resultCode, data);
        photo.onReceiveValue(result);
        photo = null;
    }

    @Override protected void onDestroy() {
        if (photo != null) photo.onReceiveValue(null);
        if (view != null) view.destroy();
        super.onDestroy();
    }
}
