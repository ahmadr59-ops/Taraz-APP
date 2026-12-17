package app.taraz.taraz

object BankSmsQuickFilter {
    private val otpRegex = Regex(
        "(رمز|پویا|کد\\s*(?:تایید|تأیید|فعال|ورود)|OTP)",
        RegexOption.IGNORE_CASE
    )
    private val balanceRegex = Regex("(?:مانده|موجودی)\\s*:?\\s*\\d")
    private val amountRegex = Regex("\\d[\\d,٬]{2,}")
    private val financialKeywordRegex = Regex(
        "(برداشت|واریز|واريز|مبلغ|خرید|خريد|انتقال|کسر|پرداخت|بدهکار|بستانکار|مانده|موجودی|(?:^|\\n|:)\\s*[+\\-]\\s*\\d)",
        RegexOption.MULTILINE
    )

    fun toEnDigits(input: String): String {
        val sb = StringBuilder(input.length)
        for (ch in input) {
            val code = ch.code
            when {
                code in 0x06F0..0x06F9 -> sb.append((48 + (code - 0x06F0)).toChar())
                code in 0x0660..0x0669 -> sb.append((48 + (code - 0x0660)).toChar())
                else -> sb.append(ch)
            }
        }
        return sb.toString()
    }

    fun normalize(raw: String): String {
        return toEnDigits(raw)
            .replace('ي', 'ی')
            .replace('ك', 'ک')
            .replace("\u200c", " ")
            .replace("\r", "")
            .replace(Regex("\\s+"), " ")
            .trim()
    }

    fun looksLikeBankTransaction(raw: String): Boolean {
        val norm = normalize(raw)
        if (norm.length < 10) return false
        if (otpRegex.containsMatchIn(norm) && !balanceRegex.containsMatchIn(norm)) {
            return false
        }
        return amountRegex.containsMatchIn(norm) && financialKeywordRegex.containsMatchIn(norm)
    }

    fun dedupKey(raw: String, timestampMs: Long): String {
        val norm = normalize(raw)
        // 2-minute bucket prevents duplicate capture from both SMS_RECEIVED and NotificationListener
        val bucket = timestampMs / 120_000L
        var h = 0x811c9dc5.toInt()
        for (ch in norm) {
            h = h xor ch.code
            h *= 0x01000193
        }
        return "${h.toUInt().toString(16)}_$bucket"
    }
}
