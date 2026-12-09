package com.codejsha.bookstore.settlement.support

import com.codejsha.bookstore.settlement.application.port.SettlementRunLock
import com.codejsha.bookstore.settlement.application.port.repo.DailySettlementRepo
import com.codejsha.bookstore.settlement.application.port.repo.DailySettlementResult
import com.codejsha.bookstore.settlement.application.port.repo.SettlementDetailRepo
import com.codejsha.bookstore.settlement.application.port.repo.SettlementDetailResult
import com.codejsha.bookstore.settlement.application.port.support.TransactionRunner
import com.codejsha.bookstore.settlement.domain.model.option.SettlementQueryOption
import com.codejsha.platform.shared.data.ActorContext
import org.springframework.data.domain.Page
import org.springframework.data.domain.PageImpl
import org.springframework.data.domain.Pageable
import java.time.LocalDate
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

class FakeTransactionRunner : TransactionRunner {
    override fun <T> tx(block: () -> T): T = block()
}

class FakeDailySettlementRepo(
    private val rows: List<DailySettlementResult>,
) : DailySettlementRepo {
    override fun findAll(
        option: SettlementQueryOption, pageable: Pageable, context: ActorContext
    ): Page<DailySettlementResult> {
        val filtered = rows.filter { row ->
            (option.settlementDate == null || row.settlementDate == option.settlementDate) &&
                (option.status == null || row.status == option.status)
        }
        return PageImpl(filtered, pageable, filtered.size.toLong())
    }

    override fun findOne(uid: UUID, context: ActorContext): DailySettlementResult =
        rows.firstOrNull { it.uid == uid }
            ?: throw NoSuchElementException("Settlement with uid $uid not found")
}

class FakeSettlementRunLock(
    heldBy: Map<LocalDate, String> = emptyMap(),
) : SettlementRunLock {

    private val holders = ConcurrentHashMap<LocalDate, String>().apply { putAll(heldBy) }

    override fun tryAcquire(targetDate: LocalDate, ownerToken: String): Boolean =
        holders.putIfAbsent(targetDate, ownerToken) == null

    override fun isHeldBy(targetDate: LocalDate, ownerToken: String): Boolean =
        holders[targetDate] == ownerToken

    override fun release(targetDate: LocalDate, ownerToken: String): Boolean =
        holders.remove(targetDate, ownerToken)

    fun isHeld(targetDate: LocalDate): Boolean = holders.containsKey(targetDate)

    fun holderOf(targetDate: LocalDate): String? = holders[targetDate]
}

class FakeSettlementDetailRepo(
    private val rows: List<SettlementDetailResult>,
) : SettlementDetailRepo {
    override fun findAllByBucket(
        settlementDate: LocalDate,
        currency: String,
        paymentMethod: String?,
        context: ActorContext,
    ): List<SettlementDetailResult> =
        rows.filter {
            it.settlementDate == settlementDate &&
                it.currency == currency &&
                it.paymentMethod == paymentMethod
        }
}
