// Runs only for the pages listed in run_worker_first; files skip it.
export default {
  fetch(request, env) {
    const url = new URL(request.url);
    if (url.protocol === 'http:' && url.hostname === 'deeryvocab.com') {
      url.protocol = 'https:';
      return Response.redirect(url.href, 301);
    }
    return env.ASSETS.fetch(request);
  },
};
