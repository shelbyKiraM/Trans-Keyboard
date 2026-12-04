// Link cleaner for both the Trans keyboard's format tool and BetterTouchTool.
// - Trans keyboard: runs this file with the text as $text. There's no return up here, so it
//   calls format($text). Short links (lnkd.in, t.co, bit.ly…) get expanded too.
// - BTT: call clipboardManips(). It formats a link on the clipboard and copies it back, only
//   when something changed (so setting the clipboard doesn't re-trigger it for nothing).
// - Actions: ran with return format($text); {{file contents}}

/* test:
https://www.tiktok.com/t/ZTSVS4acG/
https://www.instagram.com/reel/DctoG0XBUQv/
https://www.instagram.com/reel/DbDvVAFPfZD/?igsh=MzRlODBiNWFlZA==
https://youtu.be/JlpuVHdZyqI?t=4&si=BIrd7elSNHkBoqTY
https://www.youtube.com/watch?v=JlpuVHdZyqI?t=4&si=BIrd7elSNHkBoqTY
https://www.youtube.com/watch?v=JlpuVHdZyqI?t=4
https://youtube.com/shorts/sMxcUah14p0?si=RClFnhlLOyWDKK7x&t=0

gay https://www.instagram.com/reel/DbDvVAFPfZD/?igsh=MzRlODBiNWFlZA==
/**/

function format(t) {
	// More than 2 lines, or no link: only squeeze runs of spaces.
	if (!/https?:\/\//.test(t) || t.split(/\r\n|\r|\n/).length > 2) return t.replace(/ +/g, ' ').trim()

	// Short links expand to where they lead (the keyboard has expandURL; it needs Full Access).
	// TikTok links without an @ (tiktok.com/t/…, vm.tiktok.com/…) lead to the @…/video/… page.
	if (typeof expandURL == 'function')
		t = t.replace(/https?:..(lnkd\.in|t\.co|bit\.ly|tinyurl\.com|buff\.ly|ow\.ly)\/\S+/gi, expandURL)
		.replace(/https?:\/\/(?:www\.|vm\.|vt\.|m\.)?tiktok\.com\/(?!@)\S+/gi, expandURL)

	t = t
	// Strip tracking params
	.replace(/[?&](si|is|share|feature|igsi|igsh|stkn|utm_[^=]+)=[^&\s]*/gi, (m, p, o, s) => m[0] == '?' && /&/.test(s) ? '?' : '')
	// Revert html entities
	.replace(/&amp;/gi, '&')

	if (/youtu.be.[^?&/]|youtube.com.(watch..?v=|shorts.)/.test(t)) {
		// Rewrite only the link, so text around it stays.
		t = t.replace(/\S*(?:youtu.be.[^?&/]|youtube.com.(?:watch..?v=|shorts.))\S*/i, url => {
			const ts = url.match(/[?&#]t=([^&#\s]+)/)?.[1]
			?.replace(/^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s?)?$/, (_, h = 0, m = 0, s = 0) => +s + h * 3600 + m * 60)
			// BTT kept https for YouTube; the phone scripts used http.
			return 'http://youtu.be/' + url.match(/(?:youtu.be.|v=|shorts.)([^?&/#\s]+)/)[1] + (ts ? '?t=' + ts : '')
		})


	} else if (/facebook.com/i.test(t)) {
		t = stripAllParams(t)


	} else if (/instagram.com/i.test(t)) {
		t = stripAllParams(t)
		// zzinstagram → vx2instagram
		.replace(/https?:..(?:www.)?zzinstagram.com.([^\?\s]*)\??/i, 'http://vx2instagram.com/$1')
		// instagram → zzinstagram
		.replace(/https?:..w?w?w?.?v?x?instagram.com.(?:p|reels?)?.([^\?\s]*)\??/i, 'http://zzinstagram.com/p/$1')
		// vx2instagram → vxinstagram
		.replace('vx2instagram', 'vxinstagram')


	} else if (/tiktok.co.+@/i.test(t)) {
		// full tiktok link → strip query, then tfxktok
		t = t.replace(/(:\/\/[^?\s]*)\?\S*/, '$1').replace(/https?:..(?:www.|vm.|m.)?tiktok.com/, 'http://tfxktok.com')

/**/
	} else if (/(toebeantheories|t.mblr).com/i.test(t)) {
		t = t
		// Tumblr blog → custom domain
		.replace(/https?:..www.toebeantheories.com.post.([^?\s]*)\??/i, 'http://toebeantheories.com/$1')
		.replace(/https?:..(?:www.)?toebeantheories.com.([^?\s]*)\??/i, 'http://toebeantheories.com/$1')
		.replace(/https?:..(?:www.)?tumblr.com.toebeantheories.([^?\s]*)\??/i, 'http://toebeantheories.com/$1')
		.replace(/https?:..(?:www.)?tumblr.com.([^/]+).([^?\s]*)\??/i, 'http://$1.tumblr.com/$2')
/**/

	} else if (/e(621|926).net/.test(t)) {
		t = t.replace(/https:..(e621|e926)/, 'http://$1')

	} else if (/(twitter|x).com/.test(t)) {
		t = t
		// fxtwitter → yiffx on second run.
		.replace(/https?:..(?:www.|m.)?(?:fx)(?:twitter|x).com.([^\?\s]*)/i, 'http://yiffx.com/$1')
		// Twitter/X not yiffy things → fxtwitter
		.replace(/https?:..(?:www.|m.)?(?:vx|fixu?p?v?x?)?(?:x|twitter).com.([^\?\s]*)/i, 'http://fxtwitter.com/$1')
		// strip query (?s=46&t=…)
		.replace(/(:\/\/[^?\s]*)\?\S*/, '$1')

	} else {
		t = t
		// furaffinity → xfuraffinity
		.replace(/https?:..(?:www.)?f?x?furaffinity.(...).([^\?\s]*)\??/i, 'http://xfuraffinity.$1/$2')

		// tiktok → tfx2ktok
		.replace(/https?:..(?:www.|vm.|m.)?(tiktok|tnktok).com/, 'http://tfx2ktok.com')
		// tfxktok → tnktok
		.replace(/https?:..(?:www.)?tfxktok.com.([^\?\s]*)/i, 'http://tnktok.com/$1')
		// tfx2ktok → tfxktok
		.replace('tfx2k', 'tfxk')

		// Bluesky → xbsky, with xbsky.app's short URL format
		// foo.bsky.social profile → foo.xbsky.app
		.replace(/https?:..(?:www.)?f?v?x?bsky.app.p(?:rofile)?.([^.]+).bsky.social.p(?:ost)?.([^?\s/]*)/i, 'https://$1.xbsky.app/p/$2')
		.replace(/https?:..([^.]+).bsky.social/gi, 'https://$1.xbsky.app')
		.replace(/https?:..(?:www.|m.)?f?v?x?bsky.app/gi, 'https://xbsky.app')
		.replace(/https:..xbsky.app.profile.([^/?#\s]+).post.([^/?#\s]+)/gi, 'https://xbsky.app/p/$1/p/$2')
	}
	// simplify dupe "?&" and strip a trailing ?, & or /
	return t.replace(/(:\/\/[^?\s]*)\?&/, '$1?').replace(/(:\/\/\S*)[?&/](?=\s|$)/g, '$1')
}

async function clipboardManips(id = false, clip = '') {
	if (await get_string_variable({variable_name: 'skipClipboardManip'}) === '1')
		return await set_persistent_string_variable({variable_name: 'skipClipboardManip', to: '0'})

	clip = clip == '' ? await get_clipboard_content({asBase64: false}) : String(clip)
	if (/(^blob:|\[INSTA-VIDEO\])/m.test(clip ?? '')) {
		await set_clipboard_content(clip.replace(/(^blob:.*$|\[INSTA-VIDEO\])/gm, ''))
		return 'empty or non-url clip?'
	}
	// Only a link on 1–2 lines; anything else on the clipboard stays as it is.
	if (!clip || !/https?:\/\//.test(clip) || clip.split(/\r\n|\r|\n/).length > 2) return clip

	const t = format(clip)
	if (t != clip) await set_clipboard_content(t)
	return t
}

function stripAllParams(i) { return i.replace(/\?[^\s]+/, '') }