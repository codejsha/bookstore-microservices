package com.codejsha.bookstore.admin.infrastructure.adapter.restcontroller

import com.codejsha.bookstore.admin.application.usecase.SettlementUseCase
import com.codejsha.bookstore.admin.domain.model.external.SettlementBucket
import com.codejsha.bookstore.admin.domain.model.external.SettlementDetailLine
import com.codejsha.bookstore.admin.domain.model.option.SettlementQueryOption
import com.codejsha.bookstore.admin.infrastructure.support.auth.ForbiddenException
import com.codejsha.bookstore.admin.infrastructure.support.auth.HttpPrincipalResolver
import com.codejsha.platform.shared.data.ActorContext
import com.codejsha.platform.shared.data.ActorType
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.mockito.BDDMockito.given
import org.mockito.Mockito.mock
import org.mockito.Mockito.verify
import org.mockito.Mockito.verifyNoInteractions
import org.springframework.data.domain.PageImpl
import org.springframework.data.domain.Pageable
import org.springframework.mock.web.MockHttpServletRequest
import org.springframework.web.context.request.RequestContextHolder
import org.springframework.web.context.request.ServletRequestAttributes
import tools.jackson.databind.ObjectMapper
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneOffset
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class AdminSettlementControllerTest {

    private val resolver = HttpPrincipalResolver(ObjectMapper())
    private val controllerContext = ActorContext(actorId = 0L, actorType = ActorType.USER)

    private fun bindPrincipal(roles: String?) {
        val request = MockHttpServletRequest()
        request.addHeader("X-User-Id", "11111111-1111-1111-1111-111111111111")
        roles?.let { request.addHeader("X-User-Roles", it) }
        RequestContextHolder.setRequestAttributes(ServletRequestAttributes(request))
    }

    @AfterEach
    fun clearPrincipal() {
        RequestContextHolder.resetRequestAttributes()
    }

    @Test
    fun `every settlement endpoint rejects a caller without the STAFF role`() {
        bindPrincipal(roles = "USER")
        val useCase = mock(SettlementUseCase::class.java)
        val controller = AdminSettlementController(useCase, resolver)

        assertFailsWith<ForbiddenException> { controller.adminSettlementsListSettlements(null, null, null) }
        assertFailsWith<ForbiddenException> { controller.adminSettlementsReadSettlement(BUCKET_UID) }
        verifyNoInteractions(useCase)
    }

    @Test
    fun `readSettlement maps the bucket and its detail lines onto the response`() {
        bindPrincipal(roles = "STAFF,USER")
        val useCase = mock(SettlementUseCase::class.java)
        val controller = AdminSettlementController(useCase, resolver)
        given(useCase.findSettlement(BUCKET_UID, controllerContext)).willReturn(bucket(withDetails = true))

        val body = controller.adminSettlementsReadSettlement(BUCKET_UID).body!!

        assertEquals(BUCKET_UID, body.uid)
        assertEquals(DATE, body.settlementDate)
        assertEquals("USD", body.currency)
        assertEquals(10_000L, body.grossAmount)
        assertEquals(-500L, body.refundAmount)
        assertEquals("CONFIRMED", body.status)
        assertEquals(1, body.details?.size)
        val line = body.details!!.first()
        assertEquals(DETAIL_UID, line.uid)
        assertEquals("REFUND", line.sourceType)
        assertEquals(-500L, line.amount)
    }

    @Test
    fun `list maps buckets without detail lines`() {
        bindPrincipal(roles = "STAFF,USER")
        val useCase = mock(SettlementUseCase::class.java)
        val controller = AdminSettlementController(useCase, resolver)
        val unpaged = Pageable.unpaged()
        val option = SettlementQueryOption(settlementDate = DATE, status = "CONFIRMED")
        given(useCase.findAllSettlements(option, unpaged, controllerContext))
            .willReturn(PageImpl(listOf(bucket(withDetails = false)), unpaged, 1))

        val body = controller.adminSettlementsListSettlements(DATE, "CONFIRMED", null).body!!

        assertEquals(1L, body.total)
        assertEquals(BUCKET_UID, body.items.first().uid)
        assertEquals("CONFIRMED", body.items.first().status)
    }

    private fun bucket(withDetails: Boolean) = SettlementBucket(
        uid = BUCKET_UID,
        settlementDate = DATE,
        currency = "USD",
        paymentMethod = "card",
        grossAmount = 10_000L,
        refundAmount = -500L,
        feeAmount = 300L,
        netAmount = 9_200L,
        paymentCount = 4,
        refundCount = 1,
        status = "CONFIRMED",
        details = if (withDetails) {
            listOf(
                SettlementDetailLine(
                    uid = DETAIL_UID,
                    sourceType = "REFUND",
                    sourceId = "src-1",
                    paymentId = "pay-1",
                    amount = -500L,
                    currency = "USD",
                    paymentMethod = "card",
                    occurredAt = TS,
                ),
            )
        } else {
            emptyList()
        },
        createdAt = TS,
        updatedAt = null,
    )

    private companion object {
        const val BUCKET_UID = "22222222-2222-2222-2222-222222222222"
        const val DETAIL_UID = "33333333-3333-3333-3333-333333333333"
        val DATE: LocalDate = LocalDate.of(2026, 7, 1)
        val TS: OffsetDateTime = OffsetDateTime.of(2026, 7, 2, 0, 0, 0, 0, ZoneOffset.UTC)
    }
}
