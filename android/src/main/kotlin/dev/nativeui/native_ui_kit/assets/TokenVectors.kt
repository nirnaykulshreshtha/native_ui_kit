package dev.nativeui.native_ui_kit.assets

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

/** Material icons that `material-icons-core` leaves out. */
internal object TokenVectors {
    val download by icon("M5,20h14v-2H5V20z M19,9h-4V3H9v6H5l7,7L19,9z")
    val pause by icon("M6,19h4V5H6V19z M14,5v14h4V5H14z")
    val stop by icon("M6,6h12v12H6z")
    val music by icon("M12,3v10.55c-0.59,-0.34 -1.27,-0.55 -2,-0.55 -2.21,0 -4,1.79 -4,4s1.79,4 4,4 4,-1.79 4,-4V7h4V3H12z")
    val video by icon("M18,4l2,4h-3l-2,-4h-2l2,4h-3l-2,-4H8l2,4H7L5,4H4C2.9,4 2,4.9 2,6v12c0,1.1 0.9,2 2,2h16c1.1,0 2,-0.9 2,-2V4H18z")
    val skipPrevious by icon("M6,6h2v12H6z M9.5,12l8.5,6V6z")
    val skipNext by icon("M6,18l8.5,-6L6,6z M16,6v12h2V6z")
    val replay10 by icon("M12,5V1L7,6l5,5V7c3.31,0 6,2.69 6,6s-2.69,6 -6,6 -6,-2.69 -6,-6H4c0,4.42 3.58,8 8,8s8,-3.58 8,-8 -3.58,-8 -8,-8z M9,11.5h1.6v5H9.4v-3.9H9z M12,11.5h3v5h-3z M13.1,12.6v2.8h0.8v-2.8z")
    val forward10 by icon("M18,13c0,3.31 -2.69,6 -6,6s-6,-2.69 -6,-6 2.69,-6 6,-6v4l5,-5 -5,-5v4c-4.42,0 -8,3.58 -8,8s3.58,8 8,8 8,-3.58 8,-8z M9,11.5h1.6v5H9.4v-3.9H9z M12,11.5h3v5h-3z M13.1,12.6v2.8h0.8v-2.8z")
    val speed by icon("M20.38,8.57l-1.23,1.85a8,8 0,0 1,-0.22 7.58H5.07A8,8 0,0 1,15.58 6.85l1.85,-1.23A10,10 0,0 0,3.35 19a2,2 0,0 0,1.72 1h13.85a2,2 0,0 0,1.74 -1,10 10,0 0,0 -0.27,-10.44z M10.59,15.41a2,2 0,0 0,2.83 0l5.66,-8.49 -8.49,5.66a2,2 0,0 0,0 2.83z")
    val fullscreen by icon("M7,14H5v5h5v-2H7z M5,10h2V7h3V5H5z M17,17h-3v2h5v-5h-2z M14,5v2h3v3h2V5z")
    val fullscreenExit by icon("M5,16h3v3h2v-5H5z M8,8H5v2h5V5H8z M14,19h2v-3h3v-2h-5z M16,8V5h-2v5h5V8z")
    val fillScreen by icon("M3,3h18c1.1,0 2,0.9 2,2v14c0,1.1 -0.9,2 -2,2H3c-1.1,0 -2,-0.9 -2,-2V5c0,-1.1 0.9,-2 2,-2z M3,5v14h18V5z M19,12h-2v3h-3v2h5z M7,9h3V7H5v5h2z")
    val fitScreen by icon("M17,4h3c1.1,0 2,0.9 2,2v2h-2V6h-3z M4,8V6h3V4H4c-1.1,0 -2,0.9 -2,2v2z M20,16v2h-3v2h3c1.1,0 2,-0.9 2,-2v-2z M7,18H4v-2H2v2c0,1.1 0.9,2 2,2h3z M6,8h12v8H6z")
    val pictureInPicture by icon("M19,7h-8v6h8z M3,3h18c1.1,0 2,0.9 2,2v14c0,1.1 -0.9,2 -2,2H3c-1.1,0 -2,-0.9 -2,-2V5c0,-1.1 0.9,-2 2,-2z M3,5v14h18V5z")

    private fun icon(path: String) = lazy(LazyThreadSafetyMode.PUBLICATION) {
        ImageVector.Builder(
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).addPath(addPathNodes(path), fill = SolidColor(Color.Black)).build()
    }
}
