/*
 * JERICHO-specific application configuration.
 */

package io.element.android.appconfig

object JerichoConfig {
    /**
     * The room JERICHO opens when the app starts. Set to null to disable the behaviour and land on the room list.
     */
    const val DEFAULT_ROOM_ID: String? = "!j7L8qKiSneEMeU2e02vYobzbCugx74VeN5IxybP19L0"

    /**
     * Guards the auto-open above so it happens once per app start rather than every time the room list is shown.
     */
    var hasAutoOpenedDefaultRoom: Boolean = false
}
