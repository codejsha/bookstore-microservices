package com.codejsha.bookstore.settlement.infrastructure.adapter.restcontroller

import com.codejsha.bookstore.settlement.application.usecase.SettlementUseCase
import com.codejsha.bookstore.settlement.infrastructure.support.auth.ForbiddenException
import com.codejsha.bookstore.settlement.infrastructure.support.auth.HttpPrincipalResolver
import com.codejsha.bookstore.settlement.infrastructure.support.auth.UnauthorizedException
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import org.mockito.Mockito.mock
import org.mockito.Mockito.verifyNoInteractions
import org.springframework.mock.web.MockHttpServletRequest
import org.springframework.web.context.request.RequestContextHolder
import org.springframework.web.context.request.ServletRequestAttributes
import tools.jackson.databind.ObjectMapper
import kotlin.test.assertFailsWith

class SettlementControllerTest {

    private val resolver = HttpPrincipalResolver(ObjectMapper())

    private fun bindPrincipal(roles: String?) {
        val request = MockHttpServletRequest()
        request.addHeader("X-User-Id", ACTOR_UID)
        roles?.let { request.addHeader("X-User-Roles", it) }
        RequestContextHolder.setRequestAttributes(ServletRequestAttributes(request))
    }

    @AfterEach
    fun clearPrincipal() {
        RequestContextHolder.resetRequestAttributes()
    }

    @Test
    fun `settlementEndpoints_callerLacksStaffRole_throwsForbidden`() {
        bindPrincipal(roles = "USER")
        val settlementUseCase = mock(SettlementUseCase::class.java)
        val controller = SettlementController(settlementUseCase, resolver)

        assertFailsWith<ForbiddenException> { controller.settlementsGetAll(null, null, null) }
        assertFailsWith<ForbiddenException> { controller.settlementsRead(SETTLEMENT_UID) }
        verifyNoInteractions(settlementUseCase)
    }

    @Test
    fun `settlementEndpoints_callerNotAuthenticated_throwsUnauthorized`() {
        val settlementUseCase = mock(SettlementUseCase::class.java)
        val controller = SettlementController(settlementUseCase, resolver)

        assertFailsWith<UnauthorizedException> { controller.settlementsGetAll(null, null, null) }
        assertFailsWith<UnauthorizedException> { controller.settlementsRead(SETTLEMENT_UID) }
        verifyNoInteractions(settlementUseCase)
    }

    private companion object {
        const val ACTOR_UID = "11111111-1111-1111-1111-111111111111"
        const val SETTLEMENT_UID = "22222222-2222-2222-2222-222222222222"
    }
}
