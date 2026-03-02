package com.cubeage.sdk.models

import kotlinx.serialization.Serializable

/**
 * Player session info returned from the server after successful init.
 */
@Serializable
data class PlayerInfo(
    val sessionId: String,
    val createdAt: String
)
