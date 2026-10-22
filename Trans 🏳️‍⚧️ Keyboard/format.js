/* test:
 https://www.tiktok.com/t/ZTSVS4acG/
 
 https://www.instagram.com/reel/DbDvVAFPfZD/?igsh=MzRlODBiNWFlZA==
 
 https://youtu.be/JlpuVHdZyqI?t=4&si=BIrd7elSNHkBoqTY
 
 https://www.youtube.com/watch?v=JlpuVHdZyqI?t=4&si=BIrd7elSNHkBoqTY
 
 https://www.youtube.com/watch?v=JlpuVHdZyqI?t=4
 
 https://youtube.com/shorts/sMxcUah14p0?si=RClFnhlLOyWDKK7x
 /**/

var ts, t = $text
// Strip tracking params
.replace(/[?&](si|is|share|feature|igsi|igsh|stkn|utm_[^=]+)=[^&\s]*/gi,(m, p, o, s)=>{return m[0] == '?' && /&/.test(s) ? '?' : ''})

if (/youtu.be.[^?&/]|youtube.com.(watch..?v=|shorts.)/.test(t)) {
	ts = t.match(/[?&#]t=([^&#\s]+)/)?.[1]
	?.replace(/^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s?)?$/, (_,h=0,m=0,s=0)=>+s+h*3600+m*60);
	t='https://youtu.be/'+(t.match(/(?:youtu.be.|v=|shorts.)([^?&/#\s]+)/)[1])
	+(ts ? '?t='+ts : '')
} else if (/tiktok.co.+@/.test(t)) {
	// full tiktok link → strip query, then tfxktok
	t = t.replace(/\?\S*/, '').replace(/https?:..(?:www.|vm.|m.)?tiktok.com/, 'http://tfxktok.com')
} else if (/t.mblr.com/.test(t)) {
	t = t
	// Tumblr blog → custom domain
	.replace(/https?:..(?:www.)?tumblr.com.toebeantheories.([^\?\s]*).?/i, 'http://toebeantheories.com/$1')
	.replace(/https?:..(?:www.)?tumblr.com.([^/]+).([^?\s]*).?/i, 'http://$1.tumblr.com/$2')
} else if (/(twitter|x).com/.test(t)) {
	t = t
	// fxtwitter → yiffx on second run.
	.replace(/https?:..(?:www.|m.)?(?:fx)(?:twitter|x).com.([^\?\s]*)/i, 'http://yiffx.com/$1')
	// Twitter/X not yiffy things → fxtwitter
	.replace(/https?:..(?:www.|m.)?(?:vx|fixu?p?v?x?)?(?:x|twitter).com.([^\?\s]*)/i, 'http://fxtwitter.com/$1')
	// strip query (?s=46&t=…)
	.replace(/\?\S*/, '')
} else {
	t = t
	// furaffinity → xfuraffinity
	.replace(/https?:..(?:www.)?f?x?furaffinity.(...).([^\?\s]*).?/i, 'http://xfuraffinity.$1/$2')
	
	// zzinstagram → vx2instagram */
	.replace(/https?:..(?:www.)?zzinstagram.com.([^\?\s]*).?/i,
					 'http://vx2instagram.com/$1')
	// instagram → zzinstagram
	.replace(/https?:..(?:www.)?(?:vx)?instagram.com.(?:p|reels?)?.([^\?\s]*).?/i,'http://zzinstagram.com/p/$1')
	// vx2instagram → vxinstagram
	.replace('vx2instagram','vxinstagram')
	
	// tiktok → tfx2ktok
	.replace(/https?:..(?:www.|vm.|m.)?(tiktok|tnktok).com/, 'http://tfx2ktok.com')
	// tfxktok → tnktok
	.replace(/https?:..(?:www.)?tfxktok.com.([^\?\s]*)/i, 'http://tnktok.com/$1')
	// tfx2ktok → tfxktok
	.replace('tfx2k','tfxk')
	
	/**
	 * Bluesky → xbsky
	 * updated to use cool new short URL format for xbsky.app
	 **/
	.replace(/https?:..(?:www.)?bsky.app.profile.([^/\s]+).bsky.social.post.([^?\s/]*)/i, 'https://$1.xbsky.app/p/$2')
	// foo.bsky.social profile → foo.xbsky.app
	.replace(/https?:..(?:(?:www.)?bsky.app.profile.)?([^/\s]+).bsky.social(?=[/?#\s]|$)/gi, 'https://$1.xbsky.app')
	.replace(/https?:..(?:www.|m.)?f?x?bsky.app/gi, 'https://xbsky.app')
	.replace(/https:..xbsky.app.profile.([^/?#\s]+).post.([^/?#\s]+)/gi, 'https://xbsky.app/p/$1/p/$2')
}
t = t.replace(/\?&/, '?').replace(/[?&/]$/, '')
// simplify dupe "?&" and strip trailing [/&?]

return t
