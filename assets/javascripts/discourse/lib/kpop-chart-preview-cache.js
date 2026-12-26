import { ajax } from "discourse/lib/ajax";

const CACHE_TTL = 30_000;
const EMBED_CACHE_TTL = 60_000;
const cache = new Map();
const inflight = new Map();
const embedCache = new Map();
const embedInflight = new Map();

function cacheKey({ title, tags, raw, topicId }) {
  return [
    topicId || "draft",
    title || "",
    Array(tags).join(","),
    (raw || "").slice(0, 20_000),
  ].join("\u0001");
}

function embedKey(params) {
  return [
    params.topic_id || "",
    params.artist || "",
    params.album || "",
  ].join("\u0001");
}

export function fetchDraftMatch(context) {
  const key = cacheKey(context);
  const now = Date.now();
  const hit = cache.get(key);

  if (hit && now - hit.at < CACHE_TTL) {
    return Promise.resolve(hit.data);
  }

  if (inflight.has(key)) {
    return inflight.get(key);
  }

  const promise = ajax("/kpop-charts/preview.json", {
    type: "POST",
    data: {
      title: context.title || "",
      tags: Array(context.tags),
      raw: (context.raw || "").slice(0, 20_000),
      topic_id: context.topicId || null,
    },
  })
    .then((data) => {
      cache.set(key, { at: Date.now(), data });
      inflight.delete(key);
      return data;
    })
    .catch((error) => {
      inflight.delete(key);
      throw error;
    });

  inflight.set(key, promise);
  return promise;
}

export function fetchEmbed(params) {
  const key = embedKey(params);
  const now = Date.now();
  const hit = embedCache.get(key);

  if (hit && now - hit.at < EMBED_CACHE_TTL) {
    return Promise.resolve(hit.data);
  }

  if (embedInflight.has(key)) {
    return embedInflight.get(key);
  }

  const promise = ajax("/kpop-charts/embed.json", { data: params })
    .then((data) => {
      embedCache.set(key, { at: Date.now(), data });
      embedInflight.delete(key);
      return data;
    })
    .catch((error) => {
      embedInflight.delete(key);
      throw error;
    });

  embedInflight.set(key, promise);
  return promise;
}

export function clearDraftMatchCache() {
  cache.clear();
  inflight.clear();
  embedCache.clear();
  embedInflight.clear();
}
