/*
 * Copyright (c) 2025 Element Creations Ltd.
 * Copyright 2025 New Vector Ltd.
 *
 * SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-Element-Commercial.
 * Please see LICENSE files in the repository root for full details.
 */

package config

object BuildTimeConfig {
    const val APPLICATION_ID = "chat.jericho.app"
    const val APPLICATION_NAME = "JERICHO"
    // Must stay on Element's scheme: matrix.org's OAuth server rejects a custom redirect_uri at
    // dynamic client registration ("invalid_redirect_uri"), which blocks sign-in entirely.
    val METADATA_HOST_REVERSED: String? = "io.element.android"
    val OAUTH_CLIENT_URL_PATH: String? = "apps/android"
    // matrix.org's OAuth server rejects client registration without a client_uri, and the app
    // derives client_uri from this value. Leaving it null blocks sign-in entirely.
    val URL_WEBSITE: String? = "https://element.io"
    val URL_LOGO: String? = null
    val URL_COPYRIGHT: String? = null
    val URL_ACCEPTABLE_USE: String? = null
    val URL_PRIVACY: String? = null
    val URL_POLICY: String? = null
    val SERVICES_MAPTILER_BASE_URL: String? = null
    val SERVICES_MAPTILER_APIKEY: String? = null
    val SERVICES_MAPTILER_LIGHT_MAPID: String? = null
    val SERVICES_MAPTILER_DARK_MAPID: String? = null
    val SERVICES_POSTHOG_HOST: String? = null
    val SERVICES_POSTHOG_APIKEY: String? = null
    val SERVICES_SENTRY_DSN: String? = null
    val SERVICES_SENTRY_DSN_RUST: String? = null
    val BUG_REPORT_URL: String? = null
    val BUG_REPORT_APP_NAME: String? = null
    const val PUSH_CONFIG_INCLUDE_FIREBASE: Boolean = true
    const val PUSH_CONFIG_INCLUDE_UNIFIED_PUSH: Boolean = true
    val PUSHER_APP_ID_RELEASE: String? = "chat.jericho.app"
    val PUSHER_APP_ID_DEBUG: String? = null
    val PUSHER_APP_ID_NIGHTLY: String? = null
    const val ELEMENT_LINKS_ENABLED: Boolean = true
    const val ELEMENT_MOBILE_LINK_PATH: String = "/element/"
    const val MATRIX_SCHEME_LINKS_ENABLED: Boolean = false
}
