const fs = require('fs');
const path = require('path');
const vm = require('vm');

const moduleDir = path.join(__dirname, '..', '..', 'terraform', 'modules', 'frontdoor');
const exceptions = JSON.parse(fs.readFileSync(path.join(moduleDir, 'url_rewriter_exceptions.json'), 'utf8'));
const template = fs.readFileSync(path.join(moduleDir, 'url_rewriter.js.tftpl'), 'utf8');

function renderUrlRewriter(extraExceptions = []) {
    const mergedExceptions = [...new Set([...exceptions, ...extraExceptions])];
    const rendered = template.replace('${jsonencode(exceptions)}', JSON.stringify(mergedExceptions));

    return vm.runInNewContext(`${rendered}\nhandler;`);
}

const url_rewriter = renderUrlRewriter();
const url_rewriter_with_nft_exceptions = renderUrlRewriter(['local']);

describe('url_rewriter_extra_exceptions validation', () => {
    const variables = fs.readFileSync(path.join(moduleDir, 'variables.tf'), 'utf8');
    const validation = variables.split('variable "url_rewriter_extra_exceptions" {')[1].split('\n}')[0];

    it.each([
        ['local', true],
        ['Local_1-health', true],
        ['0', true],
        ['.', false],
        ['*', false],
        ['', false],
        [' ', false],
        ['local/epc', false],
        ['-local', false],
        ['_local', false],
        ['local.epc', false],
    ])('validates exception %j as %s', (segment, valid) => {
        const pattern = validation.match(/can\(regex\("([^"]+)", segment\)\)/);

        expect(pattern).not.toBeNull();
        expect(new RegExp(pattern[1]).test(segment)).toBe(valid);
    });
});

describe('url_rewriter', () => {
    it('returns the original url for a URL that does not include one of our domain names', () => {
        // given
        const event = createRequestEvent('www.not-our-service.gov.uk', '/dashboard');

        // when
        const new_event = url_rewriter(event);

        // then
        expect(new_event.headers.host.value + new_event.uri).toBe('www.not-our-service.gov.uk/dashboard');
    });

    it('does not rewrite NFT local EPC health paths', () => {
        const event = createRequestEvent(registerHomeToRentHost, '/local/epc/health');

        const new_event = url_rewriter_with_nft_exceptions(event);

        expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/local/epc/health');
    });

    it('does not rewrite NFT local GOV.UK Pay mock card paths', () => {
        const event = createRequestEvent(registerHomeToRentHost, '/local/gov-uk-pay/mock-card-page/example');

        const new_event = url_rewriter_with_nft_exceptions(event);

        expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/local/gov-uk-pay/mock-card-page/example');
    });

    it('keeps /local paths in the normal landlord route when no extra exception is configured', () => {
        const event = createRequestEvent(registerHomeToRentHost, '/local/epc/health');

        const new_event = url_rewriter(event);

        expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/landlord/local/epc/health');
    });

    it('does not affect unrelated hosts when NFT local exceptions are configured', () => {
        const event = createRequestEvent('www.not-our-service.gov.uk', '/local/epc/health');

        const new_event = url_rewriter_with_nft_exceptions(event);

        expect(new_event.headers.host.value + new_event.uri).toBe('www.not-our-service.gov.uk/local/epc/health');
    });

    it('preserves landlord, local-council, and system-operator routes', () => {
        const landlord_event = createRequestEvent(registerHomeToRentHost, '/some-page');
        const council_event = createRequestEvent(searchLandlordHomeInformationHost, '/some-page');
        const operator_event = createRequestEvent(searchLandlordHomeInformationHost, '/system-operator/manage-council-users/1');

        expect(url_rewriter_with_nft_exceptions(landlord_event).uri).toBe('/landlord/some-page');
        expect(url_rewriter_with_nft_exceptions(council_event).uri).toBe('/local-council/some-page');
        expect(url_rewriter_with_nft_exceptions(operator_event).uri).toBe('/system-operator/manage-council-users/1');
    });

    describe('for the register-home-to-rent domain', () => {
        it('inserts /landlord into a URL whose first path segment is not an exception', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/some-page');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/landlord/some-page');
        });

        it('returns the original url if the first path segment after the domain is already /landlord', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/landlord/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/landlord/dashboard');
        });

        it('inserts /landlord into a URL which has a /landlord segment, but not as the first path segment', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/some-page/landlord');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/landlord/some-page/landlord');

        })

        it('inserts /landlord into a URL where the first path segment is /local-council', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/local-council/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/landlord/local-council/dashboard');
        });

        it('returns the original url for the /signout endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/signout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/signout');
        });

        it('returns the original url for the /confirm-sign-out endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/confirm-sign-out');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/confirm-sign-out');
        });

        it('returns the original url for the /error/* endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/error/some-error');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/error/some-error');
        });

        it('returns the original url for the /assets endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/assets');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/assets');
        });

        it('returns the original url for the /id-verification endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/id-verification');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/id-verification');
        });

        it('returns the original url for the /logout endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/logout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/logout');
        });

        it('returns the original url for the /oauth2 endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/oauth2');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/oauth2');
        });

        it('returns the original url for the /healthcheck endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/healthcheck');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/healthcheck');
        });

        it('returns the original url for the /cookies endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/cookies');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/cookies');
        });

        it('returns the original url for the /maintenance endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/maintenance');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/maintenance');
        });

        it('returns the original url for the /.well-known endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/.well-known/security.txt');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/.well-known/security.txt');
        });

        it('returns the original url for the /login endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/login/oauth2/code/one-login');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/login/oauth2/code/one-login');
        });

        it('returns the original url for the /cross-site-entry endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/cross-site-entry/landlord/register-property/payment-return');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/cross-site-entry/landlord/register-property/payment-return');
        });

        // "dashboard" is an exception so /dashboard reaches the app unrewritten. The app redirects it to /, which the
        // URL rewriter turns into /landlord or /local-council, sending each user to their own dashboard (or landlord
        // registration). If it were rewritten to /landlord/dashboard, users without a landlord account would get a 403.
        it('returns the original url for the /dashboard endpoint', () => {
            // given
            const event = createRequestEvent(registerHomeToRentHost, '/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-home-to-rent.communities.gov.uk/dashboard');
        });
    });

    describe('for the search-landlord-home-information domain', () => {
        it('inserts /local-council into a URL whose first path segment is not an exception', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/some-page');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/local-council/some-page');
        });

        it('returns the original url if the first path segment after the domain is already /local-council', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/local-council/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/local-council/dashboard');
        });

        it('inserts /local-council into a URL which has a /local-council segment, but not as the first path segment', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/some-page/local-council');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/local-council/some-page/local-council');

        })

        it('inserts /local-council into a URL where the first path segment is /landlord', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/landlord/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/local-council/landlord/dashboard');
        });

        it('returns the original url for the /signout endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/signout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/signout');
        });

        it('returns the original url for the /confirm-sign-out endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/confirm-sign-out');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/confirm-sign-out');
        });

        it('returns the original url for the /error/* endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/error/some-error');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/error/some-error');
        });

        it('returns the original url for the /assets endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/assets');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/assets');
        });

        it('returns the original url for the /id-verification endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/id-verification');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/id-verification');
        });

        it('returns the original url for the /logout endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/logout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/logout');
        });

        it('returns the original url for the /oauth2 endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/oauth2');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/oauth2');
        });

        it('returns the original url for the /healthcheck endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/healthcheck');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/healthcheck');
        });

        it('returns the original url for the /cookies endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/cookies');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/cookies');
        });

        it('returns the original url for the /maintenance endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/maintenance');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/maintenance');
        });

        it('returns the original url for the /.well-known endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/.well-known/security.txt');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/.well-known/security.txt');
        });

        it('returns the original url for the /system-operator/manage-council-users endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/system-operator/manage-council-users/1');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/system-operator/manage-council-users/1');
        });

        it('returns the original url for the /system-operator base path', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/system-operator');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/system-operator');
        });

        it('returns the original url for the /login endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/login/oauth2/code/one-login');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/login/oauth2/code/one-login');
        });

        it('returns the original url for the /dashboard endpoint', () => {
            // given
            const event = createRequestEvent(searchLandlordHomeInformationHost, '/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://search-landlord-home-information.communities.gov.uk/dashboard');
        });
    });

    describe('for the register-your-rental-property domain', () => {
        it('inserts /landlord into a URL whose first path segment is not an exception', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/some-page');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/landlord/some-page');
        });

        it('returns the original url if the first path segment after the domain is already /landlord', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/landlord/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/landlord/dashboard');
        });

        it('inserts /landlord into a URL which has a /landlord segment, but not as the first path segment', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/some-page/landlord');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/landlord/some-page/landlord');
        })

        it('inserts /landlord into a URL where the first path segment is /local-council', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/local-council/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/landlord/local-council/dashboard');
        });

        it('returns the original url for the /signout endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/signout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/signout');
        });

        it('returns the original url for the /confirm-sign-out endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/confirm-sign-out');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/confirm-sign-out');
        });

        it('returns the original url for the /error/* endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/error/some-error');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/error/some-error');
        });

        it('returns the original url for the /assets endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/assets');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/assets');
        });

        it('returns the original url for the /id-verification endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/id-verification');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/id-verification');
        });

        it('returns the original url for the /logout endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/logout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/logout');
        });

        it('returns the original url for the /oauth2 endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/oauth2');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/oauth2');
        });

        it('returns the original url for the /healthcheck endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/healthcheck');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/healthcheck');
        });

        it('returns the original url for the /cookies endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/cookies');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/cookies');
        });

        it('returns the original url for the /accessibility-statement endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/accessibility-statement');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/accessibility-statement');
        });

        it('returns the original url for the /maintenance endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/maintenance');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/maintenance');
        });

        it('returns the original url for the /.well-known endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/.well-known/security.txt');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/.well-known/security.txt');
        });

        it('returns the original url for the /login endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/login/oauth2/code/one-login');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/login/oauth2/code/one-login');
        });

        it('returns the original url for the /dashboard endpoint', () => {
            // given
            const event = createRequestEvent(registerYourRentalPropertyHost, '/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://register-your-rental-property.service.gov.uk/dashboard');
        });
    });

    describe('for the check-rental-property-or-landlord domain', () => {
        it('inserts /local-council into a URL whose first path segment is not an exception', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/some-page');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/local-council/some-page');
        });

        it('returns the original url if the first path segment after the domain is already /local-council', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/local-council/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/local-council/dashboard');
        });

        it('inserts /local-council into a URL which has a /local-council segment, but not as the first path segment', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/some-page/local-council');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/local-council/some-page/local-council');
        })

        it('inserts /local-council into a URL where the first path segment is /landlord', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/landlord/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/local-council/landlord/dashboard');
        });

        it('returns the original url for the /signout endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/signout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/signout');
        });

        it('returns the original url for the /confirm-sign-out endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/confirm-sign-out');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/confirm-sign-out');
        });

        it('returns the original url for the /error/* endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/error/some-error');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/error/some-error');
        });

        it('returns the original url for the /assets endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/assets');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/assets');
        });

        it('returns the original url for the /id-verification endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/id-verification');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/id-verification');
        });

        it('returns the original url for the /logout endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/logout');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/logout');
        });

        it('returns the original url for the /oauth2 endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/oauth2');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/oauth2');
        });

        it('returns the original url for the /healthcheck endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/healthcheck');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/healthcheck');
        });

        it('returns the original url for the /cookies endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/cookies');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/cookies');
        });

        it('returns the original url for the /accessibility-statement endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/accessibility-statement');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/accessibility-statement');
        });

        it('returns the original url for the /maintenance endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/maintenance');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/maintenance');
        });

        it('returns the original url for the /.well-known endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/.well-known/security.txt');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/.well-known/security.txt');
        });

        it('returns the original url for the /system-operator/manage-council-users endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/system-operator/manage-council-users/1');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/system-operator/manage-council-users/1');
        });

        it('returns the original url for the /system-operator base path', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/system-operator');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/system-operator');
        });

        it('returns the original url for the /login endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/login/oauth2/code/one-login');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/login/oauth2/code/one-login');
        });

        it('returns the original url for the /dashboard endpoint', () => {
            // given
            const event = createRequestEvent(checkRentalPropertyOrLandlordHost, '/dashboard');

            // when
            const new_event = url_rewriter(event);

            // then
            expect(new_event.headers.host.value + new_event.uri).toBe('https://check-rental-property-or-landlord.communities.gov.uk/dashboard');
        });
    });
});


function createRequestEvent(host, endpoint) {
    return {
        request: {
            method: 'GET',
            uri: endpoint,
            headers: {
                host: {
                    value: host
                }
            }
        }
    };
}

const registerHomeToRentHost = 'https://register-home-to-rent.communities.gov.uk';
const searchLandlordHomeInformationHost = 'https://search-landlord-home-information.communities.gov.uk';
const registerYourRentalPropertyHost = 'https://register-your-rental-property.service.gov.uk';
const checkRentalPropertyOrLandlordHost = 'https://check-rental-property-or-landlord.communities.gov.uk';