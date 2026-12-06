package com.egyptguide

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.pager.PageSize
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.abs

// Choosing instead of typing. Anything a person would otherwise type out of a known set is turned on a
// wheel here: the number of days, how many people, the city, the languages, a price. Every picker keeps
// a «يدوي» button for the value that is not in the list, so nothing becomes impossible to enter.

private fun pad(s: String) = s.padStart(2, '0')

fun numberOptions(from: Int, to: Int, step: Int = 1): List<String> {
  val out = ArrayList<String>()
  var v = from
  while (v <= to) { out.add(I18n.num(v)); v += step }
  return out
}

// Typed Arabic-Indic digits become plain digits before anything is stored, so the value keeps parsing.
fun digitsOnly(s: String): String = I18n.toAscii(s).filter { it in '0'..'9' }

val SPOKEN_LANGS = listOf(
  "Arabic" to "عربي", "English" to "انجليزي", "German" to "ألماني", "French" to "فرنسي",
  "Russian" to "روسي", "Spanish" to "إسباني", "Italian" to "إيطالي", "Chinese" to "صيني",
  "Japanese" to "ياباني", "Turkish" to "تركي", "Portuguese" to "برتغالي", "Dutch" to "هولندي"
)

fun langName(code: String): String =
  SPOKEN_LANGS.firstOrNull { it.first == code }?.let { if (I18n.lang == "ar") it.second else it.first } ?: code

// The wheel itself: a column of values the user turns until the one he wants sits under the band.
@Composable
fun Wheel(options: List<String>, selected: Int, onSelected: (Int) -> Unit, modifier: Modifier = Modifier) {
  if (options.isEmpty()) return
  val itemHeight = 46.dp
  val rows = 5
  val pager = rememberPagerState(initialPage = selected.coerceIn(0, options.size - 1), pageCount = { options.size })
  LaunchedEffect(pager.currentPage) { onSelected(pager.currentPage) }
  Box(modifier.fillMaxWidth().height(itemHeight * rows), contentAlignment = Alignment.Center) {
    Box(Modifier.fillMaxWidth().height(itemHeight).align(Alignment.Center)
      .background(GoldDark.copy(alpha = 0.12f), RoundedCornerShape(10.dp)))
    VerticalPager(
      state = pager,
      pageSize = PageSize.Fixed(itemHeight),
      contentPadding = PaddingValues(vertical = itemHeight * (rows / 2)),
      modifier = Modifier.fillMaxWidth()
    ) { page ->
      val away = (page - pager.currentPage).let { abs(it) }.coerceAtMost(3)
      val f = (away / 2f).coerceIn(0f, 1f)
      Box(Modifier.fillMaxWidth().height(itemHeight), contentAlignment = Alignment.Center) {
        Text(options[page], fontSize = 20.sp,
          fontWeight = if (away == 0) FontWeight.Bold else FontWeight.Normal,
          color = if (away == 0) GoldDark else Color.DarkGray,
          modifier = Modifier.graphicsLayer { alpha = 1f - 0.55f * f; scaleX = 1f - 0.15f * f; scaleY = 1f - 0.15f * f })
      }
    }
  }
}

// The field that shows the current value and opens the wheel.
@Composable
fun PickerField(label: String, value: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
  Column(modifier.fillMaxWidth().clickable(onClick = onClick)
    .border(1.dp, Color(0xFF9E9E9E), RoundedCornerShape(4.dp))
    .padding(horizontal = 14.dp, vertical = 10.dp)) {
    Text(label, fontSize = 12.sp, color = Color.DarkGray)
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
      Text(value, fontSize = 16.sp, fontWeight = FontWeight.Medium)
      Text("▾", fontSize = 16.sp, color = GoldDark)
    }
  }
}

// One value out of a list, with «يدوي» for the value that is not in it.
@Composable
fun PickerDialog(
  title: String,
  options: List<String>,
  selected: Int,
  manualHint: String,
  onPick: (Int) -> Unit,
  onManual: (String) -> Unit,
  onDismiss: () -> Unit,
) {
  var manual by remember { mutableStateOf(false) }
  var typed by remember { mutableStateOf("") }
  var idx by remember { mutableStateOf(selected.coerceIn(0, (options.size - 1).coerceAtLeast(0))) }
  AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(title, fontWeight = FontWeight.Bold) },
    text = {
      if (manual) {
        OutlinedTextField(typed, { typed = it }, Modifier.fillMaxWidth(), label = { Text(manualHint) }, singleLine = true)
      } else {
        Wheel(options, idx, { idx = it })
      }
    },
    confirmButton = {
      TextButton(onClick = { if (manual) onManual(typed.trim()) else onPick(idx) }) {
        Text(t("Done", "تمام"), fontWeight = FontWeight.Bold)
      }
    },
    dismissButton = {
      Row {
        TextButton(onClick = { manual = !manual }) { Text(if (manual) t("List", "القائمة") else t("Manual", "يدوي")) }
        TextButton(onClick = onDismiss) { Text(t("Cancel", "إلغاء")) }
      }
    }
  )
}

// Several values out of a list: the guide's languages. Tapping a row adds or removes it, and «يدوي»
// takes a language that is not on the list.
@Composable
fun MultiPickerDialog(
  title: String,
  options: List<String>,
  chosen: List<String>,
  manualHint: String,
  onDone: (List<String>) -> Unit,
  onDismiss: () -> Unit,
) {
  var picked by remember { mutableStateOf(chosen) }
  var typed by remember { mutableStateOf("") }
  AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(title, fontWeight = FontWeight.Bold) },
    text = {
      Column {
        LazyColumn(Modifier.heightIn(max = 300.dp)) {
          items(options.size) { i ->
            val v = options[i]
            val on = picked.contains(v)
            Row(Modifier.fillMaxWidth().clickable {
              picked = if (on) picked - v else picked + v
            }.padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
              Text(if (on) "✓" else "○", color = GoldDark, fontWeight = FontWeight.Bold)
              Text("  " + langName(v), fontSize = 16.sp, fontWeight = if (on) FontWeight.Bold else FontWeight.Normal)
            }
          }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
          OutlinedTextField(typed, { typed = it }, Modifier.weight(1f), label = { Text(manualHint) }, singleLine = true)
          TextButton(onClick = {
            val v = typed.trim()
            if (v.isNotBlank() && !picked.contains(v)) { picked = picked + v; typed = "" }
          }) { Text(t("Add", "ضيف")) }
        }
      }
    },
    confirmButton = { TextButton(onClick = { onDone(picked) }) { Text(t("Done", "تمام"), fontWeight = FontWeight.Bold) } },
    dismissButton = { TextButton(onClick = onDismiss) { Text(t("Cancel", "إلغاء")) } }
  )
}
