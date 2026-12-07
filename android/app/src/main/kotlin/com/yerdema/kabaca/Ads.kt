package com.yerdema.kabaca

import android.app.Activity
import android.os.Build
import android.os.SystemClock
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.widget.FrameLayout
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.RequestConfiguration
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.gms.ads.rewarded.ServerSideVerificationOptions
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Ads (lib/data/ads.dart), Android only: Google's Mobile Ads SDK called
 * straight from here, so no Flutter plugin and nothing in the iOS build.
 *
 * Dart decides when an ad may show (lib/core/ad_policy.dart); this class
 * only asks for consent (UMP: a form for players in the EEA and the UK),
 * keeps one interstitial and one rewarded ad loaded, and shows them. The
 * banner is a native view laid over the bottom of the Flutter view, above
 * the navigation bar; Flutter leaves that much room empty.
 */
class Ads(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.yerdema.kabaca/ads")

    private var interstitialUnit: String? = null
    private var rewardedUnit: String? = null
    private var bannerUnit: String? = null
    private var started = false

    private var interstitial: InterstitialAd? = null
    private var interstitialAt = 0L
    private var loadingInterstitial = false
    private var rewarded: RewardedAd? = null
    private var rewardedAt = 0L
    private var loadingRewarded = false

    private var banner: AdView? = null
    private var bannerSlot: FrameLayout? = null
    private var bannerShown = false

    private val consent: ConsentInformation =
        UserMessagingPlatform.getConsentInformation(activity)

    init {
        channel.setMethodCallHandler(::onCall)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> start(call, result)
            "showInterstitial" -> showInterstitial(result)
            "rewardedReady" -> result.success(fresh(rewarded, rewardedAt).also { if (!it) loadRewarded() })
            "showRewarded" -> showRewarded(
                call.argument<String>("userId"),
                call.argument<String>("customData"),
                result,
            )
            "showBanner" -> result.success(showBanner())
            "hideBanner" -> {
                hideBanner()
                result.success(null)
            }
            "privacyOptionsRequired" -> result.success(
                consent.privacyOptionsRequirementStatus ==
                    ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED,
            )
            "showPrivacyOptions" -> UserMessagingPlatform.showPrivacyOptionsForm(activity) {
                result.success(consent.canRequestAds())
            }
            else -> result.notImplemented()
        }
    }

    /**
     * Asks for consent where the law needs it, then starts the SDK. Answers
     * whether ads may be requested. Without consent the SDK is not started
     * and nothing is sent to Google.
     */
    private fun start(call: MethodCall, result: MethodChannel.Result) {
        interstitialUnit = call.argument<String>("interstitial")
        rewardedUnit = call.argument<String>("rewarded")
        bannerUnit = call.argument<String>("banner")
        var answered = false
        val done = {
            if (!answered) {
                answered = true
                if (consent.canRequestAds()) startSdk()
                result.success(consent.canRequestAds())
            }
        }
        consent.requestConsentInfoUpdate(
            activity,
            ConsentRequestParameters.Builder().build(),
            { UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) { done() } },
            { done() },
        )
    }

    private fun startSdk() {
        if (started) return
        started = true
        // A general audience: no ads above "parental guidance".
        MobileAds.setRequestConfiguration(
            RequestConfiguration.Builder()
                .setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_PG)
                .build(),
        )
        // Google asks for the start off the main thread.
        Thread { MobileAds.initialize(activity) {} }.start()
        loadInterstitial()
        loadRewarded()
    }

    /** A loaded ad is good for an hour; one kept longer is dropped. */
    private fun fresh(ad: Any?, at: Long) =
        ad != null && SystemClock.elapsedRealtime() - at < 55 * 60 * 1000L

    private fun loadInterstitial() {
        val unit = interstitialUnit ?: return
        if (!started || loadingInterstitial || fresh(interstitial, interstitialAt)) return
        loadingInterstitial = true
        InterstitialAd.load(activity, unit, AdRequest.Builder().build(), object : InterstitialAdLoadCallback() {
            override fun onAdLoaded(ad: InterstitialAd) {
                interstitial = ad
                interstitialAt = SystemClock.elapsedRealtime()
                loadingInterstitial = false
            }

            override fun onAdFailedToLoad(error: LoadAdError) {
                loadingInterstitial = false
            }
        })
    }

    private fun loadRewarded() {
        val unit = rewardedUnit ?: return
        if (!started || loadingRewarded || fresh(rewarded, rewardedAt)) return
        loadingRewarded = true
        RewardedAd.load(activity, unit, AdRequest.Builder().build(), object : RewardedAdLoadCallback() {
            override fun onAdLoaded(ad: RewardedAd) {
                rewarded = ad
                rewardedAt = SystemClock.elapsedRealtime()
                loadingRewarded = false
            }

            override fun onAdFailedToLoad(error: LoadAdError) {
                loadingRewarded = false
            }
        })
    }

    /** Answers when the ad is closed: true if it showed, false if none was ready. */
    private fun showInterstitial(result: MethodChannel.Result) {
        val ad = interstitial
        if (!fresh(ad, interstitialAt)) {
            interstitial = null
            loadInterstitial()
            result.success(false)
            return
        }
        interstitial = null
        var answered = false
        ad!!.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() {
                if (!answered) result.success(true)
                answered = true
                loadInterstitial()
            }

            override fun onAdFailedToShowFullScreenContent(error: AdError) {
                if (!answered) result.success(false)
                answered = true
                loadInterstitial()
            }
        }
        ad.show(activity)
    }

    /**
     * Answers when the ad is closed: "earned" if the player watched it to
     * the reward, "closed" if not, "none" if no ad was ready. [userId] and
     * [customData] go to the server-side verification callback.
     */
    private fun showRewarded(userId: String?, customData: String?, result: MethodChannel.Result) {
        val ad = rewarded
        if (!fresh(ad, rewardedAt)) {
            rewarded = null
            loadRewarded()
            result.success("none")
            return
        }
        rewarded = null
        if (userId != null || customData != null) {
            val options = ServerSideVerificationOptions.Builder()
            if (userId != null) options.setUserId(userId)
            if (customData != null) options.setCustomData(customData)
            ad!!.setServerSideVerificationOptions(options.build())
        }
        var earned = false
        var answered = false
        ad!!.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() {
                if (!answered) result.success(if (earned) "earned" else "closed")
                answered = true
                loadRewarded()
            }

            override fun onAdFailedToShowFullScreenContent(error: AdError) {
                if (!answered) result.success("none")
                answered = true
                loadRewarded()
            }
        }
        ad.show(activity) { earned = true }
    }

    /** Shows the banner; answers the room it takes in dp (0 without one). */
    private fun showBanner(): Int {
        val unit = bannerUnit ?: return 0
        if (!started) return 0
        val content = activity.findViewById<FrameLayout>(android.R.id.content) ?: return 0
        val density = activity.resources.displayMetrics.density
        var view = banner
        if (view == null) {
            val widthPx = if (content.width > 0) content.width else activity.resources.displayMetrics.widthPixels
            val size = AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
                activity,
                (widthPx / density).toInt(),
            )
            view = AdView(activity).apply {
                adUnitId = unit
                setAdSize(size)
            }
            val slot = FrameLayout(activity).apply {
                addView(view, FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER_HORIZONTAL,
                ))
                // Above the navigation bar, which Flutter keeps clear too.
                setOnApplyWindowInsetsListener { v, insets ->
                    v.setPadding(0, 0, 0, navigationBarHeight(insets))
                    insets
                }
            }
            content.addView(slot, FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM,
            ))
            slot.requestApplyInsets()
            banner = view
            bannerSlot = slot
            view.loadAd(AdRequest.Builder().build())
        } else {
            view.resume()
        }
        bannerSlot?.visibility = View.VISIBLE
        bannerShown = true
        return view.adSize?.height ?: 0
    }

    private fun hideBanner() {
        if (!bannerShown) return
        bannerShown = false
        bannerSlot?.visibility = View.GONE
        banner?.pause()
    }

    @Suppress("DEPRECATION")
    private fun navigationBarHeight(insets: WindowInsets): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            insets.getInsets(WindowInsets.Type.navigationBars()).bottom
        } else {
            insets.systemWindowInsetBottom
        }

    fun onPause() {
        if (bannerShown) banner?.pause()
    }

    fun onResume() {
        if (bannerShown) banner?.resume()
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        banner?.destroy()
        banner = null
        bannerSlot = null
    }
}
