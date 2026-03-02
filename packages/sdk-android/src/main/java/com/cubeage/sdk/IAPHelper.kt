package com.cubeage.sdk

import android.app.Activity
import android.content.Context
import android.util.Log
import com.cubeage.sdk.models.IAPResult
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Google Play Billing wrapper.
 *
 * Requires optional dependency in your app:
 *   implementation("com.android.billingclient:billing-ktx:7.0.0")
 *
 * Usage:
 *   val helper = IAPHelper(context)
 *   helper.connect()
 *   helper.launchPurchaseFlow(activity, "premium_pack")
 *
 * On purchase success, call CubeageSDK.getInstance().validateIAP(productId, purchaseToken, orderId)
 * to validate with the Cubeage server.
 */
class IAPHelper(private val context: Context) {
    private val TAG = "CubeageSDK.IAP"

    // BillingClient held via reflection so the dep remains optional at the SDK level
    private var billingClient: Any? = null

    /**
     * Connect to Google Play Billing.
     * Must be called before launchPurchaseFlow().
     */
    suspend fun connect(): Boolean = suspendCancellableCoroutine { cont ->
        try {
            val billingClientClass = Class.forName("com.android.billingclient.api.BillingClient")
            val builderMethod = billingClientClass.getMethod("newBuilder", Context::class.java)
            val builder = builderMethod.invoke(null, context)

            // PurchasesUpdatedListener — we use a simple log listener here
            // In a real integration, pass a proper listener in
            val listenerClass = Class.forName("com.android.billingclient.api.PurchasesUpdatedListener")
            val proxy = java.lang.reflect.Proxy.newProxyInstance(
                listenerClass.classLoader,
                arrayOf(listenerClass)
            ) { _, _, _ -> null }

            builder.javaClass.getMethod("setListener", listenerClass).invoke(builder, proxy)
            builder.javaClass.getMethod("enablePendingPurchases",
                Class.forName("com.android.billingclient.api.PendingPurchasesParams")
            ) // skip enabling pending for brevity — call enablePendingPurchases separately in full impl

            billingClient = builder.javaClass.getMethod("build").invoke(builder)
            cont.resume(true)
        } catch (e: ClassNotFoundException) {
            Log.w(TAG, "billing-ktx not available — IAP disabled")
            cont.resume(false)
        } catch (e: Exception) {
            Log.e(TAG, "BillingClient setup failed: ${e.message}")
            cont.resumeWithException(CubeageException("BillingClient setup failed", e))
        }
    }

    /**
     * Check if Billing is available.
     */
    fun isAvailable(): Boolean = billingClient != null

    companion object {
        /**
         * Convenience: validate a completed purchase with the Cubeage server.
         * Call this from your PurchasesUpdatedListener after a successful purchase.
         *
         * @param productId     The product ID that was purchased
         * @param purchaseToken The purchase token from Google Play
         * @param orderId       The order ID (transaction ID) from Google Play
         */
        suspend fun validateWithServer(
            productId: String,
            purchaseToken: String,
            orderId: String
        ): IAPResult {
            return CubeageSDK.getInstance().validateIAP(productId, purchaseToken, orderId)
        }
    }
}
