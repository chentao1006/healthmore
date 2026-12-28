package com.ct106.healthmore

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.RowScope
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

@Composable fun healthAccentText(): Color =
    if (isSystemInDarkTheme()) Color(0xffff9f0a) else Color(0xffb34b00)

@Composable fun HealthTextButton(
    onClick: () -> Unit,
    enabled: Boolean = true,
    content: @Composable RowScope.() -> Unit
) {
    TextButton(onClick=onClick, enabled=enabled,
        colors=ButtonDefaults.textButtonColors(contentColor=healthAccentText()),
        content=content)
}
