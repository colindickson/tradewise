# Shared AH prices (Auctionator merge server)

People upload their `Auctionator.lua`. Everyone's prices are merged per **ruleset and faction**: PvE, PvP, RP and RP-PvP, each split into Alliance and Horde. Each person downloads their own file back with the merged prices and price history in it.

## Run it

Needs Node 18 or newer. There are no packages to install.

```
node server.js
```

Then open http://localhost:8080. Settings are environment variables:

| Variable | Default | What it does |
|---|---|---|
| `PORT` | 8080 | Port to listen on |
| `DATA_DIR` | `./data` | Where uploads and merged data are kept. Back this folder up. |
| `ADMIN_TOKEN` | (none) | Turns on the admin endpoints below |
| `MAX_UPLOAD_MB` | 64 | Largest file accepted |

With Docker:

```
docker build -t price-share .
docker run -d -p 8080:8080 -v price-data:/data -e ADMIN_TOKEN=change-me price-share
```

Put it behind your usual reverse proxy (nginx, Caddy, etc.) for HTTPS. Uploads can be tens of MB, so raise the proxy's body limit. For nginx that's `client_max_body_size 64m;`.

## How the merge works

- Auctionator keeps one price list per realm in `AUCTIONATOR_PRICE_DATABASE`. Forever's build packs each list into a binary CBOR string when you log out. The server unpacks it. On upload, each person says which ruleset and faction each list is from. The page guesses from the list's name and remembers their last choice.
- For each item and day:
  - the lowest price is the lowest anyone saw
  - the highest price is the highest anyone saw
  - the quantity is the most anyone saw
  - the current price comes from whoever scanned the item most recently
- History older than 180 days before the newest day is dropped.
- The download is the person's own file, byte for byte, with only the chosen price lists replaced, written as plain Lua tables. Auctionator reads those as normal and packs them again on the next logout. Settings, shopping lists and everything else stay untouched.
- Sharing is optional. With "Share my prices" unticked, the server only merges and returns the file. It saves nothing.
- Each browser gets an anonymous contributor id (kept in the browser). Re-uploading updates that person's share instead of adding a new one.

Note: Auctionator only keeps `PRICE_HISTORY_DAYS` of history per item (21 by default). It trims older days when it next scans that item. Raise that setting in Auctionator's options to keep more of the merged history.

## Bad data

Someone could upload fake prices. Each upload is stored separately in `DATA_DIR/<pool>/c_<id>.json`, and the server log prints a line for every merge. To remove someone and rebuild that pool:

```
curl -H "Authorization: Bearer $ADMIN_TOKEN" http://localhost:8080/api/admin/contributors
curl -X POST -H "Authorization: Bearer $ADMIN_TOKEN" "http://localhost:8080/api/admin/remove?pool=pvp-horde&id=<id>"
```

One limit: if other people downloaded the merged file while bad data was in it, and then shared again, their shares contain it too.

## Tests

```
lua5.1 test/make-sample.lua <path to Auctionator's Libs/LibCBOR/LibCBOR.lua> colin.lua colin
lua5.1 test/make-sample.lua <same> friend.lua friend
node test/e2e.js colin.lua friend.lua .
lua5.1 test/check-merged.lua <LibCBOR.lua> merged.lua
```

These build sample files packed with Auctionator's own CBOR library. Then they upload two people's files and check the merged result loads as Lua: the right prices, the other settings untouched, and that it packs back with LibCBOR.

## Not yet checked against a real Forever file

The format comes from the Forever build of Auctionator's source (database version 8). The first real upload is the true test. If it fails, the page shows the error. Send it to me with the first few lines of the file.
