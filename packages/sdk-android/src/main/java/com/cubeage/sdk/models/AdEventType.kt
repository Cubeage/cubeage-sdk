package com.cubeage.sdk.models

/**
 * Common ad event types used for attribution tracking.
 */
enum class AdEventType(val eventName: String) {
    AD_IMPRESSION("ad_impression"),
    AD_CLICK("ad_click"),
    APP_INSTALL("app_install"),
    APP_OPEN("app_open"),
    LEVEL_COMPLETE("level_complete"),
    PURCHASE("purchase"),
    TUTORIAL_COMPLETE("tutorial_complete"),
    REGISTRATION("registration"),
    LOGIN("login"),
    CUSTOM("custom")
}
