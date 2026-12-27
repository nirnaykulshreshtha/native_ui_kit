package dev.nativeui.native_ui_kit.components

import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.ModalBottomSheetProperties
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SheetValue
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogWindowProvider
import dev.nativeui.native_ui_kit.bridge.*
import dev.nativeui.native_ui_kit.state.NativeViewState

/** A Material 3 modal bottom sheet with native content. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun NativeSheetContent(
    state: NativeViewState,
    config: WireViewConfig,
    props: WireSheetProps,
    closing: Boolean,
    onClosed: () -> Unit,
) {
    fun send(
        action: WireSheetAction,
        id: String? = null,
        index: Int? = null,
        text: String? = null,
    ) = state.emit(WireSheetEvent(action, itemId = id, index = index?.toLong(), text = text))

    var gone by remember { mutableStateOf(false) }
    // The sheet state starts over, hidden, when either argument changes. So both
    // stay the same objects while content updates arrive.
    val mayHide by rememberUpdatedState(props.dismissible || closing)
    val confirmValueChange = remember { { value: SheetValue -> value != SheetValue.Hidden || mayHide } }
    // Half open, the pinned button would be below the screen.
    val skipPartiallyExpanded =
        remember { props.buttonLabel != null || WireSheetDetent.MEDIUM !in props.detents }
    val sheet = rememberModalBottomSheetState(skipPartiallyExpanded, confirmValueChange)
    LaunchedEffect(closing) {
        if (!closing) return@LaunchedEffect
        sheet.hide()
        gone = true
        onClosed()
    }
    if (gone) return
    ModalBottomSheet(
        onDismissRequest = {
            gone = true
            send(WireSheetAction.DISMISSED)
        },
        modifier = Modifier.shared(config),
        sheetState = sheet,
        properties = ModalBottomSheetProperties(
            shouldDismissOnBackPress = props.dismissible && !props.showsBack,
            shouldDismissOnClickOutside = props.dismissible,
        ),
    ) {
        // The system otherwise draws a pale strip behind the navigation buttons.
        val window = (LocalView.current.parent as? DialogWindowProvider)?.window
        SideEffect {
            if (Build.VERSION.SDK_INT >= 29) window?.isNavigationBarContrastEnforced = false
        }
        BackHandler(props.showsBack) { send(WireSheetAction.BACK) }
        val texts = remember(props.page) { mutableStateMapOf<String, String>() }
        Column(Modifier.imePadding()) {
            SheetHeader(props) { send(WireSheetAction.BACK) }
            val list = rememberLazyListState()
            LaunchedEffect(props.page) { list.scrollToItem(0) }
            LazyColumn(
                state = list,
                modifier = Modifier.weight(1f, fill = false),
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 16.dp),
            ) {
                props.sections.forEachIndexed { number, section ->
                    section.header?.let { header ->
                        item(key = "header/$number") {
                            Text(
                                header,
                                style = MaterialTheme.typography.titleSmall,
                                color = MaterialTheme.colorScheme.primary,
                                modifier = Modifier
                                    .padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 8.dp)
                                    .semantics { heading() },
                            )
                        }
                    }
                    if (section.header == null && number > 0) {
                        item(key = "gap/$number") { Spacer(Modifier.height(16.dp)) }
                    }
                    itemsIndexed(section.items, key = { _, item -> "item/${item.id}" }) { index, item ->
                        Box(Modifier.padding(top = if (index == 0) 0.dp else ListItemDefaults.SegmentedGap)) {
                            when (item.kind) {
                                WireSheetItemKind.ROW -> SheetRow(state, section, item, index, ::send)
                                WireSheetItemKind.FIELD -> SheetField(
                                    item = item,
                                    text = texts[item.id] ?: item.text.orEmpty(),
                                    onText = {
                                        texts[item.id] = it
                                        send(WireSheetAction.TEXT_CHANGED, item.id, text = it)
                                    },
                                    onDone = { send(WireSheetAction.SUBMITTED, item.id, text = it) },
                                )
                                WireSheetItemKind.SEGMENTS -> SheetSegments(item) {
                                    state.selectSheetSegment(item.id, it)
                                }
                            }
                        }
                    }
                    section.footer?.let { footer ->
                        item(key = "footer/$number") {
                            Text(
                                footer,
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                            )
                        }
                    }
                }
            }
            SheetFooter(props) { send(WireSheetAction.BUTTON) }
        }
    }
}

@Composable
private fun SheetHeader(props: WireSheetProps, onBack: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(start = if (props.showsBack) 8.dp else 24.dp, end = 24.dp, bottom = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (props.showsBack) {
            IconButton(onClick = onBack) {
                TokenIcon(WireIconToken.ARROW_BACK, description = props.backLabel)
            }
            Spacer(Modifier.width(4.dp))
        }
        Column {
            Text(
                props.title,
                style = MaterialTheme.typography.titleLarge,
                modifier = Modifier.semantics { heading() },
            )
            props.subtitle?.let {
                Text(
                    it,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

@Composable
private fun SheetFooter(props: WireSheetProps, onPress: () -> Unit) {
    val label = props.buttonLabel ?: return
    Column(
        Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, top = 8.dp, bottom = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        props.buttonNote?.let {
            Text(
                it,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Button(onClick = onPress, enabled = props.buttonEnabled, modifier = Modifier.fillMaxWidth().height(56.dp)) {
            props.buttonIcon?.let {
                TokenIcon(it, Modifier.size(ButtonDefaults.IconSize))
                Spacer(Modifier.width(ButtonDefaults.IconSpacing))
            }
            Text(label, style = MaterialTheme.typography.titleMedium)
        }
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun SheetRow(
    state: NativeViewState,
    section: WireSheetSection,
    item: WireSheetItem,
    index: Int,
    send: (WireSheetAction, String?, Int?, String?) -> Unit,
) {
    val row = WireListRow(
        title = item.title,
        subtitle = item.subtitle,
        icon = item.icon,
        trailingText = item.trailingText,
        accessory = item.accessory,
        value = item.value,
        enabled = item.enabled,
        tappable = item.tappable,
        destructive = item.destructive,
    )
    val choice = item.accessory == WireListAccessory.CHECKMARK
    val image = item.image
    val leading: (@Composable () -> Unit)? = when {
        image != null -> ({
            LoadedImage(
                state.images, image, WireImageFit.COVER,
                Modifier.size(56.dp, 42.dp).clip(RoundedCornerShape(8.dp)),
            )
        })
        choice && section.multiple && item.icon == null ->
            ({ Checkbox(item.value, null, enabled = item.enabled) })
        else -> leadingSlot(row)
    }
    val end: (@Composable () -> Unit)? =
        if (choice && image != null) {
            ({ RadioButton(item.value, null, enabled = item.enabled) })
        } else {
            trailingSlot(row)
        }
    val trailing: (@Composable () -> Unit)? = if (item.menu.isEmpty()) {
        end
    } else {
        {
            Row(verticalAlignment = Alignment.CenterVertically) {
                end?.invoke()
                SheetRowMenu(item) { send(WireSheetAction.MENU, item.id, it, null) }
            }
        }
    }
    val progress = item.progress
    val supporting: (@Composable () -> Unit)? = if (item.subtitle == null && progress == null) {
        null
    } else {
        {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                item.subtitle?.let { Text(it) }
                when {
                    progress == null -> Unit
                    progress < 0 -> LinearProgressIndicator(Modifier.fillMaxWidth())
                    else -> LinearProgressIndicator({ progress.toFloat() }, Modifier.fillMaxWidth())
                }
            }
        }
    }
    SegmentedRow(
        row = row,
        index = index,
        count = section.items.size,
        onPress = { send(WireSheetAction.PRESSED, item.id, null, null) },
        container = MaterialTheme.colorScheme.surfaceContainerHigh,
        leading = leading,
        trailing = trailing,
        supporting = supporting,
        choiceRole = if (section.multiple) Role.Checkbox else Role.RadioButton,
        onToggle = { state.toggleSheetItem(item.id, it) },
    )
}

@Composable
private fun SheetRowMenu(item: WireSheetItem, onSelect: (Int) -> Unit) {
    var expanded by remember { mutableStateOf(false) }
    Box {
        IconButton(
            onClick = { expanded = true },
            modifier = Modifier.semantics { contentDescription = item.menu.joinToString { it.title } },
        ) { TokenIcon(WireIconToken.MORE_VERT) }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            MenuEntries(item.menu) {
                expanded = false
                onSelect(it)
            }
        }
    }
}

@Composable
private fun SheetField(item: WireSheetItem, text: String, onText: (String) -> Unit, onDone: (String) -> Unit) {
    val focus = remember { FocusRequester() }
    var asked by remember { mutableStateOf(false) }
    OutlinedTextField(
        value = text,
        onValueChange = onText,
        label = { Text(item.title) },
        placeholder = item.subtitle?.let { { Text(it) } },
        singleLine = true,
        keyboardOptions = KeyboardOptions(
            capitalization = KeyboardCapitalization.Sentences,
            imeAction = ImeAction.Done,
        ),
        keyboardActions = KeyboardActions(onDone = { onDone(text) }),
        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp).focusRequester(focus),
    )
    if (item.autofocus && !asked) {
        LaunchedEffect(Unit) {
            asked = true
            focus.requestFocus()
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SheetSegments(item: WireSheetItem, onSelect: (Int) -> Unit) {
    SingleChoiceSegmentedButtonRow(
        Modifier.fillMaxWidth().semantics { contentDescription = item.title },
    ) {
        item.options.forEachIndexed { index, option ->
            SegmentedButton(
                selected = index == item.selectedIndex.toInt(),
                onClick = { onSelect(index) },
                shape = SegmentedButtonDefaults.itemShape(index, item.options.size),
                icon = {},
            ) { Text(option, maxLines = 1) }
        }
    }
}
