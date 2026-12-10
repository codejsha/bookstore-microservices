CREATE SCHEMA IF NOT EXISTS ol_raw;

CREATE TABLE ol_raw.authors (
    type          text,
    key           text,
    revision      integer,
    last_modified timestamp,
    data          jsonb
);

CREATE TABLE ol_raw.works     (LIKE ol_raw.authors);
CREATE TABLE ol_raw.editions  (LIKE ol_raw.authors);
CREATE TABLE ol_raw.redirects (LIKE ol_raw.authors);
CREATE TABLE ol_raw.deletes   (LIKE ol_raw.authors);
CREATE TABLE ol_raw.other     (LIKE ol_raw.authors);

CREATE TABLE ol_raw.lists (
    type          text,
    key           text,
    revision      integer,
    last_modified timestamp,
    data          json
);

CREATE TABLE ol_raw.ratings (
    work_key    text,
    edition_key text,
    rating      smallint,
    created     date
);

CREATE TABLE ol_raw.reading_log (
    work_key    text,
    edition_key text,
    shelf       text,
    created     date
);

CREATE TABLE ol_raw.covers_metadata (
    id      bigint,
    width   integer,
    height  integer,
    created date
);

CREATE TABLE ol_raw.wikidata (
    wikidata_id text,
    data        jsonb,
    updated     timestamp
);

CREATE SCHEMA IF NOT EXISTS ol;

CREATE OR REPLACE FUNCTION ol.jarr(j jsonb) RETURNS jsonb
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE
        WHEN j IS NULL OR jsonb_typeof(j) = 'null' THEN '[]'::jsonb
        WHEN jsonb_typeof(j) = 'array' THEN j
        ELSE jsonb_build_array(j)
    END
$$;

CREATE OR REPLACE FUNCTION ol.jtext(j jsonb) RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE WHEN jsonb_typeof(j) = 'object' THEN j ->> 'value' ELSE j #>> '{}' END
$$;

CREATE OR REPLACE FUNCTION ol.jtext_arr(j jsonb) RETURNS text[]
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE WHEN j IS NULL THEN NULL
        ELSE ARRAY(SELECT e #>> '{}' FROM jsonb_array_elements(ol.jarr(j)) e)
    END
$$;

CREATE OR REPLACE FUNCTION ol.jkey(j jsonb) RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE jsonb_typeof(j)
        WHEN 'object' THEN j ->> 'key'
        WHEN 'string' THEN j #>> '{}'
    END
$$;

CREATE OR REPLACE FUNCTION ol.jkeys(j jsonb) RETURNS text[]
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE WHEN j IS NULL THEN NULL
        ELSE ARRAY(SELECT ol.jkey(e) FROM jsonb_array_elements(ol.jarr(j)) e)
    END
$$;

CREATE OR REPLACE FUNCTION ol.jint(j jsonb) RETURNS bigint
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE
        WHEN jsonb_typeof(j) = 'number' AND (j #>> '{}') ~ '^-?\d{1,18}$' THEN (j #>> '{}')::bigint
    END
$$;

CREATE OR REPLACE FUNCTION ol.jint_arr(j jsonb) RETURNS bigint[]
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE WHEN j IS NULL THEN NULL
        ELSE ARRAY(SELECT ol.jint(e) FROM jsonb_array_elements(ol.jarr(j)) e)
    END
$$;

CREATE OR REPLACE FUNCTION ol.jbool(j jsonb) RETURNS boolean
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE WHEN jsonb_typeof(j) = 'boolean' THEN (j #>> '{}')::boolean END
$$;

CREATE OR REPLACE FUNCTION ol.jts(j jsonb) RETURNS timestamp
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE
        WHEN ol.jtext(j) ~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?$' THEN ol.jtext(j)::timestamp
    END
$$;

CREATE OR REPLACE VIEW ol.authors AS
SELECT
    r.key,
    r.type,
    r.revision,
    ol.jint(r.data -> 'latest_revision')  AS latest_revision,
    ol.jts(r.data -> 'created')           AS created,
    r.last_modified,
    r.data ->> 'name'                     AS name,
    r.data ->> 'personal_name'            AS personal_name,
    r.data ->> 'fuller_name'              AS fuller_name,
    ol.jtext_arr(r.data -> 'alternate_names') AS alternate_names,
    r.data ->> 'title'                    AS title,
    r.data ->> 'enumeration'              AS enumeration,
    ol.jbool(r.data -> 'eastern_order')   AS eastern_order,
    r.data ->> 'entity_type'              AS entity_type,
    r.data ->> 'birth_date'               AS birth_date,
    r.data ->> 'death_date'               AS death_date,
    r.data ->> 'date'                     AS date,
    ol.jtext(r.data -> 'bio')             AS bio,
    r.data ->> 'location'                 AS location,
    r.data ->> 'wikipedia'                AS wikipedia,
    ol.jtext_arr(r.data -> 'uris')        AS uris,
    r.data -> 'links'                     AS links,
    ol.jint_arr(r.data -> 'photos')       AS photos,
    r.data -> 'remote_ids'                AS remote_ids,
    ol.jtext_arr(r.data -> 'source_records') AS source_records,
    r.data
FROM ol_raw.authors r;

CREATE OR REPLACE VIEW ol.works AS
SELECT
    r.key,
    r.type,
    r.revision,
    ol.jint(r.data -> 'latest_revision')  AS latest_revision,
    ol.jts(r.data -> 'created')           AS created,
    r.last_modified,
    r.data ->> 'title'                    AS title,
    r.data ->> 'subtitle'                 AS subtitle,
    ol.jtext_arr(r.data -> 'other_titles') AS other_titles,
    r.data -> 'translated_titles'         AS translated_titles,
    r.data -> 'authors'                   AS authors,
    r.data ->> 'first_publish_date'       AS first_publish_date,
    ol.jtext(r.data -> 'description')     AS description,
    ol.jtext(r.data -> 'first_sentence')  AS first_sentence,
    ol.jtext(r.data -> 'notes')           AS notes,
    r.data -> 'excerpts'                  AS excerpts,
    ol.jtext_arr(r.data -> 'subjects')       AS subjects,
    ol.jtext_arr(r.data -> 'subject_places') AS subject_places,
    ol.jtext_arr(r.data -> 'subject_times')  AS subject_times,
    ol.jtext_arr(r.data -> 'subject_people') AS subject_people,
    ol.jtext_arr(r.data -> 'genres')         AS genres,
    ol.jtext_arr(r.data -> 'dewey_number')       AS dewey_number,
    ol.jtext_arr(r.data -> 'lc_classifications') AS lc_classifications,
    ol.jkeys(r.data -> 'original_languages') AS original_languages,
    ol.jkey(r.data -> 'cover_edition')    AS cover_edition,
    ol.jint_arr(r.data -> 'covers')       AS covers,
    r.data -> 'links'                     AS links,
    r.data -> 'series'                    AS series,
    r.data -> 'identifiers'               AS identifiers,
    ol.jkeys(r.data -> 'subgenres')        AS subgenres,
    ol.jkeys(r.data -> 'content_formats')  AS content_formats,
    ol.jkeys(r.data -> 'literary_forms')   AS literary_forms,
    ol.jkeys(r.data -> 'content_warnings') AS content_warnings,
    ol.jkeys(r.data -> 'awards')           AS awards,
    r.data
FROM ol_raw.works r;

CREATE OR REPLACE VIEW ol.editions AS
SELECT
    r.key,
    r.type,
    r.revision,
    ol.jint(r.data -> 'latest_revision')  AS latest_revision,
    ol.jts(r.data -> 'created')           AS created,
    r.last_modified,
    r.data ->> 'title_prefix'             AS title_prefix,
    r.data ->> 'title'                    AS title,
    r.data ->> 'subtitle'                 AS subtitle,
    r.data ->> 'full_title'               AS full_title,
    ol.jtext_arr(r.data -> 'other_titles') AS other_titles,
    ol.jtext_arr(r.data -> 'work_titles')  AS work_titles,
    ol.jkeys(r.data -> 'works')           AS works,
    ol.jkeys(r.data -> 'authors')         AS authors,
    r.data ->> 'by_statement'             AS by_statement,
    ol.jtext_arr(r.data -> 'contributions') AS contributions,
    r.data -> 'contributors'              AS contributors,
    r.data ->> 'edition_name'             AS edition_name,
    r.data ->> 'publish_date'             AS publish_date,
    r.data ->> 'copyright_date'           AS copyright_date,
    ol.jtext_arr(r.data -> 'publishers')     AS publishers,
    ol.jtext_arr(r.data -> 'distributors')   AS distributors,
    ol.jtext_arr(r.data -> 'publish_places') AS publish_places,
    r.data ->> 'publish_country'          AS publish_country,
    ol.jkeys(r.data -> 'languages')       AS languages,
    ol.jkeys(r.data -> 'translated_from') AS translated_from,
    r.data ->> 'translation_of'           AS translation_of,
    ol.jtext_arr(r.data -> 'series')      AS series,
    ol.jint(r.data -> 'number_of_pages')  AS number_of_pages,
    r.data ->> 'pagination'               AS pagination,
    r.data ->> 'physical_format'          AS physical_format,
    r.data ->> 'physical_dimensions'      AS physical_dimensions,
    r.data ->> 'weight'                   AS weight,
    r.data ->> 'accompanying_material'    AS accompanying_material,
    ol.jtext(r.data -> 'description')     AS description,
    ol.jtext(r.data -> 'first_sentence')  AS first_sentence,
    ol.jtext(r.data -> 'notes')           AS notes,
    r.data -> 'table_of_contents'         AS table_of_contents,
    ol.jtext_arr(r.data -> 'subjects')       AS subjects,
    ol.jtext_arr(r.data -> 'subject_places') AS subject_places,
    ol.jtext_arr(r.data -> 'subject_place')  AS subject_place,
    ol.jtext_arr(r.data -> 'subject_people') AS subject_people,
    ol.jtext_arr(r.data -> 'subject_times')  AS subject_times,
    ol.jtext_arr(r.data -> 'subject_time')   AS subject_time,
    ol.jtext_arr(r.data -> 'genres')         AS genres,
    ol.jtext_arr(r.data -> 'isbn_10')        AS isbn_10,
    ol.jtext_arr(r.data -> 'isbn_13')        AS isbn_13,
    ol.jtext_arr(r.data -> 'lccn')           AS lccn,
    ol.jtext_arr(r.data -> 'oclc_numbers')   AS oclc_numbers,
    ol.jtext_arr(r.data -> 'oclc_number')    AS oclc_number,
    ol.jtext_arr(r.data -> 'local_id')       AS local_id,
    r.data -> 'identifiers'               AS identifiers,
    ol.jtext_arr(r.data -> 'dewey_decimal_class') AS dewey_decimal_class,
    ol.jtext_arr(r.data -> 'lc_classifications')  AS lc_classifications,
    r.data -> 'classifications'           AS classifications,
    r.data ->> 'ocaid'                    AS ocaid,
    ol.jtext_arr(r.data -> 'ia_box_id')   AS ia_box_id,
    ol.jbool(r.data -> 'scan_on_demand')  AS scan_on_demand,
    ol.jkeys(r.data -> 'scan_records')    AS scan_records,
    ol.jkeys(r.data -> 'collections')     AS collections,
    r.data -> 'volumes'                   AS volumes,
    ol.jtext_arr(r.data -> 'location')    AS location,
    ol.jint_arr(r.data -> 'covers')       AS covers,
    r.data -> 'links'                     AS links,
    ol.jtext_arr(r.data -> 'url')              AS url,
    ol.jtext_arr(r.data -> 'uris')             AS uris,
    ol.jtext_arr(r.data -> 'uri_descriptions') AS uri_descriptions,
    ol.jtext_arr(r.data -> 'source_records')   AS source_records,
    r.data
FROM ol_raw.editions r;

CREATE OR REPLACE VIEW ol.work_authors AS
SELECT
    r.key                                 AS work_key,
    a.ord                                 AS position,
    ol.jkey(a.e -> 'author')              AS author_key,
    ol.jkey(a.e -> 'role')                AS role,
    ol.jkey(a.e -> 'type')                AS type
FROM ol_raw.works r
CROSS JOIN LATERAL jsonb_array_elements(ol.jarr(r.data -> 'authors')) WITH ORDINALITY AS a(e, ord);

CREATE OR REPLACE VIEW ol.edition_works AS
SELECT
    r.key                                 AS edition_key,
    w.ord                                 AS position,
    ol.jkey(w.e)                          AS work_key
FROM ol_raw.editions r
CROSS JOIN LATERAL jsonb_array_elements(ol.jarr(r.data -> 'works')) WITH ORDINALITY AS w(e, ord);

CREATE OR REPLACE VIEW ol.edition_authors AS
SELECT
    r.key                                 AS edition_key,
    a.ord                                 AS position,
    ol.jkey(a.e)                          AS author_key
FROM ol_raw.editions r
CROSS JOIN LATERAL jsonb_array_elements(ol.jarr(r.data -> 'authors')) WITH ORDINALITY AS a(e, ord);

CREATE OR REPLACE VIEW ol.redirects AS
SELECT
    r.key,
    r.type,
    r.revision,
    r.last_modified,
    r.data ->> 'location'                 AS location,
    r.data
FROM ol_raw.redirects r;
