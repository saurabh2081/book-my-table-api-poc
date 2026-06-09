%dw 2.0
output application/json
---
{
"correlationId": uuid(),
"applicationName": Mule::p('application.name') ++ "-" ++ Mule::p('env'),
"integrationId": "integrationId",
"integrationOperation": "integrationOperation",
"uniqueIdentifier": "uniqueIdentifier",
"emailSendFlag": "false",
}