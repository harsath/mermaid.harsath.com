// Creates a share link from the command line:
//
//   curl -F f=@mer.txt -F days=30 https://vakzpjtoqvzxmilqnbwr.supabase.co/functions/v1/mermaid
//
// Deploy with JWT verification OFF (curl calls it without a token). It has no
// more access than the site does: it uses the same publishable key and RPC.

const SUPABASE_KEY = 'sb_publishable_gQ7JlF6hbkTQjoRsAIL8rQ_32rs1xdC'

const text = (body: string, status = 200) => new Response(body + '\n', { status })

Deno.serve(async req => {
  const form = await req.formData().catch(() => null)
  const f = form?.get('f')
  if (!form || f == null) return text('usage: curl -F f=@mer.txt [-F days=1..180, default 7] <this url>', 400)

  const days = Number(form.get('days') ?? 7)
  if (!Number.isInteger(days)) return text('error: days must be a whole number', 400)

  // create_share checks the size and the range of days
  const res = await fetch(`${Deno.env.get('SUPABASE_URL')}/rest/v1/rpc/create_share`, {
    method: 'POST',
    headers: { apikey: SUPABASE_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_code: typeof f === 'string' ? f : await f.text(), p_days: days }),
  })
  const body = await res.json().catch(() => null)
  if (!res.ok) return text(`error: ${body?.message ?? `create_share failed (${res.status})`}`, 400)
  return text(`https://mermaid.harsath.com/#${body}`)
})
