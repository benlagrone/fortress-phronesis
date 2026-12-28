"""Read-only HTTPS verification of the public Trace release."""
import argparse
import hashlib
import re
from urllib.error import HTTPError
from urllib.request import urlopen

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('reviewed_graph_sha256', type=str)
args = parser.parse_args()
if not re.fullmatch('[a-f0-9]{64}', args.reviewed_graph_sha256):
    parser.error('Expected the SHA-256 digest from the reviewed Lineage export')
bases = ('https://lineage.benjaminlagrone.com', 'https://benjaminlagrone.com/lineage')


def get(url):
    with urlopen(url, timeout=20) as response:
        if response.status != 200 or response.geturl() != url:
            raise ValueError(f'Unexpected response for {url}')
        return response.read()


def require(ok, message):
    if not ok:
        raise SystemExit(message)


require(b'href="/lineage/">Lineage</a>' in get('https://benjaminlagrone.com/'), 'Main-site navigation missing')
require(b'fortress-watch' in get('https://benjaminlagrone.com/fortress'), 'Existing Fortress page missing')
for base in bases:
    require(b'<h1>Trace</h1>' in get(base+'/'), 'Trace homepage missing')
    require(get(base+'/heraldry/').count(b'<article') == 8, 'Missing gallery entries')
    require(hashlib.sha256(get(base+'/graph.json')).hexdigest() == args.reviewed_graph_sha256, 'Unreviewed graph')
    require(b'href="../">' in get(base+'/heraldry/'), 'Gallery return link missing')
    for path in ('/.git/config','/api/graph','/lineage-graph.sqlite3','/ontology/names-and-people.jsonld','/evidence/'):
        try:
            get(base + path)
        except HTTPError as e:
            if e.code == 404:
                continue
            raise
        raise SystemExit(f'Unexpected public resource at {path}')
print('Public Trace and main site verified')
