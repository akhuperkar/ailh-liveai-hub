# Protected portfolio request

The example uses the same two-request pattern as the article. Run [portfolio.http](portfolio.http) against your own ORDS integration. Implement the request handlers and worker in the environment where you configure ORDS. The [fixed SQL template](portfolio-query.sql) provides a synthetic portfolio query for that integration.

## Configure the integration

1. Create an ORDS module with the schema-specific prefix `federation/v1/`, then define a POST template `portfolio/runs` and a GET template `portfolio/runs/:run_id`. Configure one ORDS privilege for both routes.
2. Assign the privilege to authorized OAuth clients and register their authenticated subjects in a server-side allowlist. Map the two subjects to Manager and Analyst. The submitted JSON supplies the filters. The authenticated subject supplies the role and ownership.
3. In POST, validate `request_key` as a UUID, `region` against `AMER`, `APAC`, or `EMEA`, `category` against `Cards`, `Payments`, or `Deposits`, and `min_spend` as a finite decimal in your chosen lab range. Reject extra fields. For an authorized request, store a new run ID, its owner, filters, state and timestamps. Enforce uniqueness on owner plus request key. Return the existing run on an identical replay and return 409 if that key arrives with different filters.
4. Have a bounded worker execute the fixed statement with binds. Choose `analyst_scope=1` for Analyst and `0` for Manager from the server allowlist, and reject unmapped identities before submission. Retain elapsed time, bounded result rows, and completion status. Configure limits for time and concurrent runs. The owner schema supplies the fixed view access. For production, review equivalent database-enforced row policy for all callers.
5. In GET, require the same authenticated owner and a well-formed run ID. A completed response carries status, measured elapsed time and the result rows. A request by a different client should return an authorization failure or no record.

[Oracle ORDS REST application and OAuth documentation](https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/26.2/orddg/developing-REST-applications.html)

## Try the requests

1. Set the ORDS base URL in `portfolio.http`. Obtain a short-lived token through your REST client's secret store. Run the POST with a fresh request key and copy its returned run ID to the GET.
2. Request status using the same client. A ready result uses the example shape shown below. A queued request can return 202 with the run ID and state. Pause briefly between polls.
3. Replay the same owner, request key and filters. Verify the original run ID. Test the no-token request and a different-role token against that run ID. Test the identical APAC request in the sample as both roles. Expect zero groups for Analyst and at least one for Manager on the generated fixture. This negative control exercises the US-only guard.

This example response illustrates the contract. Real times and result values depend on the fixture.

```json
{
  "run_id": "7be789a9-bf10-46e4-aa49-e5edec9bb2da",
  "state": "SUCCEEDED",
  "elapsed_seconds": 1.25,
  "result_count": 1,
  "sample_rows": [
    {"region":"APAC","category":"Cards","customer_segment":"STANDARD",
     "total_spend":2500,"avg_amount":625,"transactions":4}
  ]
}
```
