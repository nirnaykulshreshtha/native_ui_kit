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

    private fun icon(path: String) = lazy(LazyThreadSafetyMode.PUBLICATION) {
        ImageVector.Builder(
            defaultWidth = 24.dp,
            defaultHeight = 24.dp,
            viewportWidth = 24f,
            viewportHeight = 24f,
        ).addPath(addPathNodes(path), fill = SolidColor(Color.Black)).build()
    }
}
