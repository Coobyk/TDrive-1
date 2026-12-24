# tdrive.gallery

Timeline indexing, keyset pagination, month anchors and a bounded page cache.

- `item.blood`: `GalleryMeta` input, `build_gallery_item` (kind inference, taken_at fallback to upload_time), `timeline_compare` (upload_time DESC, msg_id DESC, file_id ASC), `encode_gallery_cursor` / `decode_gallery_cursor`, `month_key`, `item_month`.
- `index.blood`: `GalleryIndex` with `new`, `from_metas`, `upsert`, `remove`, `set_watched`, `page`, `page_at_anchor`, `anchor_cursor`, `anchor_offset`, `anchors_for`, `dedupe_records`; `GalleryFilter` supports kind, folder, drive and case-insensitive text.
- `cache.blood`: `GalleryCache` LRU with entry and byte budgets, `cache_key` scoped by account/channel/generation, `pin` / `revoke_lease`, `reset`, `close`, `invalidate_generation`.
- `rendition.blood`: `rendition_key` and `dedupe_renditions` (largest wins per content hash).

Cursor semantics: `next_cursor` is the key of the first item of the following
page; `page` interprets an incoming cursor inclusively, so prepending newer items
never duplicates or skips previously paged items.
