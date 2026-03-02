package com.cubeage.sdk.models

import kotlinx.serialization.Serializable

/**
 * Result of an IAP validation request.
 */
@Serializable
data class IAPResult(
    val valid: Boolean,
    val transactionId: String,
    val productId: String
)
