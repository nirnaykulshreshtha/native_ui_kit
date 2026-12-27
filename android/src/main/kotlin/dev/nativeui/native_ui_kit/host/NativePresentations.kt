package dev.nativeui.native_ui_kit.host

import android.app.Activity
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import dev.nativeui.native_ui_kit.bridge.WireComponentProps
import dev.nativeui.native_ui_kit.bridge.WireDialogProps
import dev.nativeui.native_ui_kit.bridge.WireSheetProps
import dev.nativeui.native_ui_kit.bridge.WireViewConfig
import dev.nativeui.native_ui_kit.components.NativeDialogContent
import dev.nativeui.native_ui_kit.components.NativeSheetContent
import dev.nativeui.native_ui_kit.state.NativeViewState
import dev.nativeui.native_ui_kit.theme.NativeComposeThemeWrapper

/**
 * Dialogs, menus, and sheets of one Flutter engine.
 *
 * Compose shows each in a window of its own. The view that composes them lies
 * over the activity but draws nothing and takes no touches, so the page reacts
 * again as soon as that window is gone.
 */
internal class NativePresentations(private val activityProvider: () -> Activity?) {
    private class Presentation(val state: NativeViewState) {
        /** Kept past the disposal of [state], for the closing animation. */
        var config by mutableStateOf<WireViewConfig?>(state.config)
        var closing by mutableStateOf(false)
        var container: ComposeContainer? = null
    }

    private val open = mutableMapOf<String, Presentation>()

    fun handles(props: WireComponentProps): Boolean = props is WireDialogProps || props is WireSheetProps

    /** Presents what [state] describes, or updates it. */
    fun show(state: NativeViewState): Boolean {
        open[state.viewId]?.let {
            it.config = state.config
            return true
        }
        if (activityProvider() == null) return false
        val next = Presentation(state)
        open[state.viewId] = next
        addTo(next)
        return true
    }

    /** Closes without reporting anything. The content removes itself once it is out of sight. */
    fun dismiss(viewId: String) {
        open.remove(viewId)?.let {
            it.closing = true
            if (it.container == null) return
            // Whatever happens to the animation, nothing stays behind.
            it.container?.postDelayed({ remove(it) }, CLOSE_TIMEOUT_MS)
        }
    }

    fun dismissAll() {
        val all = open.values.toList()
        open.clear()
        all.forEach(::remove)
    }

    /** Shows what is open in a new activity, after a configuration change for example. */
    fun attach() = open.values.forEach { if (it.container == null) addTo(it) }

    fun detach() = open.values.forEach(::remove)

    private fun addTo(presentation: Presentation) {
        val activity = activityProvider() ?: return
        val root = activity.findViewById<ViewGroup>(android.R.id.content) ?: return
        val container = ComposeContainer(activity, activityProvider)
        presentation.container = container
        container.composeView.setContent {
            // Changes the native side makes at once are in the state's own config.
            val config = presentation.state.config ?: presentation.config ?: return@setContent
            NativeComposeThemeWrapper(
                theme = config.theme,
                overrideMotionScheme = null,
                overrideUseDynamicColor = null,
            ) {
                when (val props = config.props) {
                    is WireDialogProps -> NativeDialogContent(
                        config, props, presentation.closing, presentation.state::pressItem,
                    )
                    is WireSheetProps -> NativeSheetContent(
                        state = presentation.state,
                        config = config,
                        props = props,
                        closing = presentation.closing,
                        onClosed = { remove(presentation) },
                    )
                    else -> Unit
                }
            }
        }
        root.addView(
            container,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT),
        )
    }

    private fun remove(presentation: Presentation) {
        val container = presentation.container ?: return
        presentation.container = null
        // Not while the composition that asked for this is still running.
        container.post {
            (container.parent as? ViewGroup)?.removeView(container)
            container.disposeHost()
        }
    }

    private companion object {
        const val CLOSE_TIMEOUT_MS = 800L
    }
}
