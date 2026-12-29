# Trace on the personal site

Trace adds an HTTPS hostname to the existing personal-site container.
The main site's port, compose project, image source, and rollback target stay
unchanged. The only new origin is lineage.benjaminlagrone.com. The application
and heraldry gallery serve static reviewed assets. Never copy the Lineage
repository, research databases, or ontology to the deployment server.

Use the personal site's existing Fortress archive release of an exact source
commit from benlagrone/benjaminlagrone.com on Contabo. The container is
benjaminlagrone-static, bound to 127.0.0.1:18020, and the source compose file
is deploy/docker-compose.fortress-phronesis.yml. Preserve the previous exact
image and compose release directory for rollback.

The main site’s Lineage link opens `/lineage/` on its existing hostname. This route and the canonical Trace hostname serve the same reviewed files. The main-site section works independently of subdomain DNS.

## Release a reviewed site archive

Use the existing production environment and the SSH identity configured for the personal site.
The deployment host needs read access to the private site repository through its existing GitHub identity.
Take the source commit and family graph digest from the reviewed personal-site checkout.
Supply the running commit as the rollback target. A stale value stops the release before any switch.

```sh
gh workflow run deploy-trace-archive.yml --repo benlagrone/fortress-phronesis --ref main \
  -f source_sha="$REVIEWED_SITE_SHA" -f previous_sha="$RUNNING_SITE_SHA" \
  -f graph_sha256="$REVIEWED_GRAPH_SHA256"
```

The workflow builds the exact Git archive on Contabo, tests a candidate container, and verifies the
public family graph and biblical chart on both hostnames. Its rollback uses the preserved previous
image and compose directory. The archive stays on the deployment host.

## Hostname activation

1. Manage DNS and delegation for benjaminlagrone.com through the GoDaddy
   registrar API. Preserve the complete existing zone, including mail and
   other subdomains. Stage its records and the lineage CNAME pointing to
   benjaminlagrone.com in the GoDaddy zone. Verify the records against the
   assigned GoDaddy nameservers before delegating to them. After the change,
   verify both the registry delegation and the public A and AAAA answers
   before certificate issuance.
2. The target runner installs the dedicated bootstrap virtual host from
   deploy/nginx/lineage.benjaminlagrone.com.bootstrap.conf for HTTP-01 using
   /var/www/letsencrypt. Keep all other virtual hosts intact and test nginx
   configuration before each reload.
3. Using the existing ACME account, issue the certificate for the single
   lineage.benjaminlagrone.com name. Install the final sibling .conf virtual
   host, which keeps HTTP-01 renewal available. Do not use the main site's
   certificate unless it already covers this hostname.
4. Build and check the exact site archive before switching the existing static
   container. Verify that the TLS host routes to the Trace root, that the main
   site shows the Lineage link, and that /fortress still serves the installer.
   Run scripts/verify-trace-release.py with the graph digest from the release.
   Restore the previous site image using the existing compose project if the
   release fails. Do not leave a public navigation link to a missing hostname.
