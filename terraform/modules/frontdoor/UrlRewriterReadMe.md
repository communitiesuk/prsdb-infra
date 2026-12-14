# URL Rewriter

url_writer is a cloudfront function that inserts a service path segment (i.e. `/landlord` or `/local-council`) into the request URL.

## Supported domains
The landlord service path is inserted for both the old (`register-home-to-rent`) and new (`register-your-rental-property`) domain names.
The local council service path is inserted for both the old (`search-landlord-home-information`) and new (`check-rental-property-or-landlord`) domain names.

## Excluded endpoints
Endpoints which are common between services such as `/error` and `/signout` are excluded from the rewriting, so do not include the service name.
Endpoints that Spring generates for us (e.g. those use for authentication) are also excluded.
The `/system-operator` path is excluded so that system operator routes on the `search-landlord-home-information` domain are not rewritten to `/local-council/system-operator/...`.
The `/login` path is excluded so that OAuth2 callback URLs (e.g. `/login/oauth2/code/one-login`) are not rewritten.
The `/cross-site-entry` path is excluded so that POSTs from other sites (e.g. a payment provider returning the user to `/cross-site-entry/landlord/register-property/payment-return`) reach the webapp's cross-site entry security filter chain, rather than being rewritten to `/landlord/cross-site-entry/...` and rejected by the landlord chain.
The `/accessibility-statement` path is excluded because the accessibility statement is a single public page shared by both services, linked from the footer on every page.

## Unit tests
We now have unit tests for this function.

CloudFront functions cannot be exported as a module, so the unit tests render the function template and use Node's `vm` module to access its handler.

## AWS console tests

The function can also be manually tested on AWS Console (see [documentation here](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/test-function.html)). This gives an indication of whether the function is fast enough (the "compute utilisation" output should be below 50 to be safe)

To test the function
- Go to AWS Console and go to the Cloudfront service.
- From the menu on the left, select "Functions" and then select the `url_rewriter` function.
- Select the "Test" tab.
- Create a new test event (or use an existing one) with:
  - Event type: Viewer request
  - Stage: Live to test the deployed version
  - Request
    - HTTP method: GET
    - URL path: endpoint, not including the domain, e.g. `/dashboard`
    - Add the domain by adding a request header with the name `Host` and value of the domain name, e.g. `https://integration.register-home-to-rent.test.communities.gov.uk``

You can either save this function to use it again later, or just run it but clicking the "Test function" button.
- Check that the output is as expected in the "Execution result" section.
- Check that "Compute utilisation" is below 50.

You can look in url_rewriter.test.js for examples of urls to test.