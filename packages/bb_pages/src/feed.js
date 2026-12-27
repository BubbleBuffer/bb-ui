// The Atom feed of the blog.
import { absolute, escape } from './html.js';

/** @param {any} site @param {any[]} posts newest first */
export function atom(site, posts) {
  const { url } = site.config;
  const dated = posts.filter((post) => post.data.date);
  const time = (post) => `${post.data.date}T00:00:00Z`;
  const entries = dated.map((post) => {
    const address = escape(absolute(url, post.out));
    return `<entry>
<title>${escape(post.title)}</title>
<link href="${address}"/>
<id>${address}</id>
<published>${time(post)}</published>
<updated>${time(post)}</updated>
${post.data.description ? `<summary>${escape(post.data.description)}</summary>\n` : ''}</entry>`;
  });
  return `<?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
<title>${escape(site.name)}</title>
<link href="${escape(absolute(url, 'blog/index.html'))}"/>
<link rel="self" href="${escape(absolute(url, site.feed))}"/>
<id>${escape(absolute(url, 'blog/index.html'))}</id>
<author><name>${escape(site.name)}</name></author>
<updated>${dated.length ? time(dated[0]) : '1970-01-01T00:00:00Z'}</updated>
${entries.join('\n')}
</feed>
`;
}
