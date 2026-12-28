<!-- shared-memory-v1
{"id":"d5bbc1bc-ad9f-4224-a8eb-1cf821f6e2b1","project":"videoteca","category":"solution","title":"Movie creation flow functional - Mailgun configured but sandbox disabled","source_agent":"opencode","version":1,"created_at":"2026-12-27T14:06:59.619Z","updated_at":"2026-12-27T14:06:59.619Z"}
-->

# Movie creation flow functional - Mailgun configured but sandbox disabled

Successfully implemented the movie creation flow and Mailgun transition:

1. **Movieservice POST /api/movies** - Fully functional. Movies can be created via `curl -X POST http://127.0.0.1:8090/api/movies -H "Content-Type: application/json" -d '{"titulo":"Test","genero_id":7}'` returning 201 with movie id.

2. **Eureka registration** - movies-service registered as `MOVIES` in Eureka, gateway routes via `lb://MOVIES` (updated from `lb://movies` to match Eureka app name).

3. **Kafka event flow** - MOVIE_ADDED event published from movies-service → kafka-service → consumed by notifications service (though email sending fails due to Mailgun sandbox being disabled).

4. **Mailgun configuration** - Complete transition from Mailpit SMTP to Mailgun HTTP API:
   - `.env`: MAILGUN_API_KEY, MAILGUN_DOMAIN, MAILGUN_FROM, NOTIFICATIONS_MAIL_RECIPIENT=yedan12938@obcma.com
   - `.env.example`: Template with placeholder values
   - `services/notifications/src/main/resources/application.yml`: mailgun.properties with ${MAILGUN_API_KEY:}, ${MAILGUN_DOMAIN:}, ${MAILGUN_FROM:}
   - `MailgunProperties.java`: isConfigured() checks apiKey + domain non-blank
   - `MailgunSender.java`: HTTP POST to https://api.mailgun.net/v3/{domain}/messages with Basic auth api:{apiKey}
   - `OutboundNotificationService.java`: attemptDelivery() via mailgunSender, best-effort (no exception propagation)
   - `KafkaConsumerListener.java`: on MOVIE_ADDED → outboundService.send() with OutboundSendRequestDto

5. **Known issue**: Mailgun sandbox `sandbox3e7eff90c32d43e2aa8c48c6e2e929ad.mailgun.org` is disabled. API calls reach Mailgun but return "Account disabled". Code is correct - needs valid Mailgun credentials or activated sandbox.

All Maven compiles succeeded, Docker images built, and stack (11 containers) is healthy. Frontend at http://127.0.0.1:3001 works with SSR and movie creation flow.
