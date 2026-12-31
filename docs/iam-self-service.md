# Account and session self-service

Call these endpoints with the current bearer token. Responses are marked
`Cache-Control: no-store`. Missing, expired or revoked sessions receive
HTTP 401. The normal audit wrapper records attempts and results.

| Method and path | Result |
|---|---|
| GET /api/v1/me | Current user, tenant, organization and effective permissions |
| GET /api/v1/me/security | Number of other live sessions and password length limits in UTF-8 bytes |
| POST /api/v1/me/sessions/revoke-others | Count of other sessions revoked for the same tenant and user |
| POST /api/v1/logout | End the current session |

Send an empty JSON object for revocation. No caller-supplied tenant, user
or session identifier selects the target. Repeating the operation returns
zero if no new session has been opened. A count never exposes peer tokens
or refreshes peer activity. Sessions are held in memory per process.
Revocation only affects the serving process, and cannot cancel work already
authorized on another request.

The password bounds reflect the existing checks for new passwords. They
are read-only. This API does not import historical credentials or change
group membership, password policy or administrator permissions.
