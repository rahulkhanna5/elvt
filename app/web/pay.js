// Opens Razorpay's own payment window. Card and UPI details go to Razorpay only. Its script loads when someone presses pay, not before.
let ready;
const load = () => (ready ??= new Promise((ok, no) => {
  const s = document.createElement('script');
  s.src = 'https://checkout.razorpay.com/v1/checkout.js';
  s.onload = ok;
  s.onerror = () => { ready = undefined; s.remove(); no(new Error('Razorpay did not load')); };
  document.head.append(s);
}));

/** Ends with 'paid', 'closed' or 'failed'. The server checks 'paid' for itself. */
window.deltoidPay = async (key, id) => {
  try {
    await load();
    return await new Promise((done) => new Razorpay({
      key, subscription_id: id, name: 'Deltoid', description: 'Premium, every month', theme: { color: '#2a0712' },
      handler: () => done('paid'), modal: { ondismiss: () => done('closed') },
    }).open());
  } catch (e) {
    console.error('Payment window failed', e);
    return 'failed';
  }
};
