const $ = id => document.getElementById(id);
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const money = value => Number(value || 0).toLocaleString('en-US',{maximumFractionDigits:2}) + ' $';
const note = (message, type) => '<div class="notice '+(type || '')+'">'+esc(message)+'</div>';
const statusText = value => ({pending:'قيد المراجعة',approved:'مقبول',rejected:'مرفوض',active:'نشط',suspended:'موقوف',in_stock:'متوفر',low_stock:'كمية محدودة',out_of_stock:'غير متوفر'}[value] || value || '—');
const orderStatusText = value => ({pending:'بانتظار رد المتجر',accepted:'تم قبول الطلب',preparing:'قيد التجهيز',ready:'جاهز للاستلام',completed:'مكتمل',rejected:'مرفوض',cancelled:'ملغى'}[value] || value || '—');
const dateText = value => value ? new Date(value).toLocaleString('ar-SY') : '—';

export function initDashboard({supabase,getSession,getProfile,refreshUser,show,navigate,onNotificationChange}) {
  let role = 'customer';
  let activeTab = 'overview';
  let admin = false;
  let primaryAdmin = false;
  let primaryAdminIssue = '';
  let orderRealtimeChannel = null;
  let orderRealtimeKey = '';
  let notificationRealtimeChannel = null;
  let userNotificationRealtimeChannel = null;
  let userNotificationRealtimeKey = '';
  const watchOrderUpdates = column => {
    const userId=session()?.user?.id;
    if(!userId||!supabase.channel)return;
    const key=role+':'+column+':'+userId;
    if(orderRealtimeKey===key)return;
    if(orderRealtimeChannel)supabase.removeChannel(orderRealtimeChannel);
    orderRealtimeKey=key;
    orderRealtimeChannel=supabase.channel('order-updates-'+role+'-'+userId)
      .on('postgres_changes',{event:'*',schema:'public',table:'orders',filter:column+'=eq.'+userId},()=>{
        if(activeTab==='orders')renderTab('orders');
      }).subscribe();
  };
  const root = () => $('accountContent');
  const session = () => getSession();
  const profile = () => getProfile();
  const setPage = (title,subtitle,tabs,initial) => {
    activeTab = initial || tabs[0][0];
    $('accountTitle').textContent = title;
    $('accountSubtitle').textContent = subtitle;
    const tabIcons = {notifications:'🔔',overview:'📊',reports:'📈',finance:'💰',homepage:'⭐',rates:'💱',merchantApplications:'🧑‍💼',requests:'📨',products:'📦',shops:'🏪',payments:'💳',paymentSettings:'⚙️',categories:'🏷️',profile:'👤',operators:'📶',orders:'🧾',subscriptions:'📅',offers:'💰',merchantApplication:'🤝',users:'👥',allOrders:'🧾',reviews:'⭐',audit:'📋'};
    const tabsElement = $('accountTabs');
    tabsElement.className = 'tabs'+(role==='admin'?' tabs-admin':'');
    tabsElement.innerHTML = tabs.map(tab => '<button type="button" class="tab '+(tab[0]===activeTab?'active':'')+'" data-dash-tab="'+esc(tab[0])+'"><span class="tab-icon" aria-hidden="true">'+(tabIcons[tab[0]]||'📌')+'</span><span class="tab-label">'+esc(tab[1])+'</span></button>').join('');
    $('accountTabs').querySelectorAll('[data-dash-tab]').forEach(button => button.addEventListener('click', () => {
      activeTab = button.dataset.dashTab;
      $('accountTabs').querySelectorAll('.tab').forEach(item => item.classList.toggle('active',item===button));
      renderTab(activeTab);
    }));
    renderTab(activeTab);
  };
  const query = async (builder) => {
    const result = await builder;
    if (result.error) throw result.error;
    return result;
  };
  const fail = (target,error) => { target.innerHTML = note(error?.message || 'تعذر تحميل البيانات. تحقق من الاتصال والصلاحيات.','error'); };
  const shell = (heading,sub,body) => '<div class="panel"><div class="dash-heading"><div><h3>'+heading+'</h3><div class="muted">'+(sub || '')+'</div></div></div>'+body+'</div>';
  const stat = (value,label) => '<div class="stat"><b>'+esc(value)+'</b><span>'+esc(label)+'</span></div>';
  const stats = items => '<div class="statrow">'+items.join('')+'</div>';

  const tableToolsMarkup = (id,placeholder) => '<div class="table-tools" id="'+id+'"><input class="field" type="search" data-table-search placeholder="'+esc(placeholder||'ابحث في السجلات...')+'" aria-label="بحث في الجدول"><label class="muted">عدد السجلات <select class="field" data-table-size aria-label="عدد السجلات في الصفحة"><option value="10">10</option><option value="20">20</option><option value="50">50</option></select></label><span class="muted" data-table-info></span><button type="button" class="btn ghost" data-table-prev disabled>السابق</button><button type="button" class="btn ghost" data-table-next>التالي</button></div>';
  const bindTableTools = (target,id) => {
    const tools=target.querySelector('#'+id); if(!tools)return;
    const rows=[...target.querySelectorAll('[data-page-row]')];
    const search=tools.querySelector('[data-table-search]'),size=tools.querySelector('[data-table-size]');
    const info=tools.querySelector('[data-table-info]'),prev=tools.querySelector('[data-table-prev]'),next=tools.querySelector('[data-table-next]');
    let page=1;
    const update=()=>{
      const term=search.value.trim().toLocaleLowerCase();
      const matched=rows.filter(row=>!term||(row.dataset.search||row.textContent).toLocaleLowerCase().includes(term));
      const pageSize=Number(size.value)||10,totalPages=Math.max(1,Math.ceil(matched.length/pageSize));
      page=Math.min(page,totalPages);
      const start=(page-1)*pageSize;
      rows.forEach(row=>row.hidden=true);
      matched.slice(start,start+pageSize).forEach(row=>row.hidden=false);
      info.textContent=matched.length?'عرض '+(start+1)+'–'+Math.min(start+pageSize,matched.length)+' من '+matched.length:'لا توجد نتائج';
      prev.disabled=page<=1;next.disabled=page>=totalPages;
    };
    search.addEventListener('input',()=>{page=1;update();});
    size.addEventListener('change',()=>{page=1;update();});
    prev.addEventListener('click',()=>{page--;update();});
    next.addEventListener('click',()=>{page++;update();});
    update();
  };
  const field = (label,id,type,value,extra) => '<div><label class="label" for="'+id+'">'+label+'</label><input class="field" id="'+id+'" type="'+(type||'text')+'" value="'+esc(value||'')+'" '+(extra||'')+'></div>';
  const options = (rows,idField,labelField,selected) => rows.map(row => '<option value="'+esc(row[idField])+'" '+(String(row[idField])===String(selected)?'selected':'')+'>'+esc(row[labelField])+'</option>').join('');
  const tabsFor = () => role==='admin'
    ? [['overview','نظرة عامة'],['reports','التقارير والتصدير'],['notifications','الإشعارات'],['users','إدارة المستخدمين'],['allOrders','طلبات المنصة'],['reviews','التقييمات والبلاغات'],...(primaryAdmin?[['audit','سجل العمليات']]:[]),['homepage','مختارات الرئيسية'],['rates','سعر الصرف'],['merchantApplications','طلبات التجار'],['requests','طلبات المنتجات'],['products','الكتالوج'],['shops','التجار والمتاجر'],...(primaryAdmin?[['payments','طلبات الاشتراك'],['finance','المالية']]:[]),['paymentSettings','إعدادات الدفع'],['categories','الأقسام والعلامات'],['operators','شركات الاتصالات'],...(primaryAdmin?[['admins','إدارة المديرين']]:[]),['profile','ملفي']]
    : role==='merchant'
      ? [['overview','نظرة عامة'],['notifications','الإشعارات'],['orders','طلبات العملاء'],['shops','متاجري'],['subscriptions','اشتراكاتي'],['offers','عروضي وأسعاري'],['requests','طلبات المنتجات'],['profile','ملفي']]
      : [['overview','نظرة عامة'],['notifications','الإشعارات'],['orders','طلباتي من المتاجر'],['merchantApplication','طلب حساب تاجر'],['profile','ملفي']];
  async function open(initialTab='overview') {
    if (!session()) { show('authView'); return; }
    show('accountView');
    $('accountContent').innerHTML = '<div class="empty">جارٍ التحقق من الصلاحيات وتحميل لوحة التحكم…</div>';
    try {
      const adminCheck = await supabase.rpc('is_current_user_admin');
      admin = !adminCheck.error && adminCheck.data === true;
      const primaryCheck = admin ? await supabase.rpc('is_current_user_primary_admin') : {data:false,error:null};
      primaryAdmin = !primaryCheck.error && primaryCheck.data === true;
      primaryAdminIssue = primaryCheck.error
        ? 'تعذر التحقق من صلاحية المدير الرئيسي: ' + (primaryCheck.error.message || 'خطأ غير معروف')
        : (admin && !primaryAdmin ? 'الحساب لديه صلاحيات مدير، لكن النظام لا يتعرف عليه كمدير رئيسي (owner).' : '');
      if (primaryAdminIssue) console.error('[Jawal] Primary admin check:', primaryCheck.error || primaryCheck.data);
      role = admin ? 'admin' : (profile()?.account_type === 'merchant' ? 'merchant' : 'customer');
      if (role==='admin' && supabase.channel && !notificationRealtimeChannel) {
        notificationRealtimeChannel = supabase.channel('admin-notifications-'+session().user.id)
          .on('postgres_changes',{event:'INSERT',schema:'public',table:'admin_notifications'},()=>{
            if(activeTab==='notifications') renderTab('notifications');
            if(onNotificationChange)onNotificationChange();
          }).subscribe();
      } else if (role!=='admin' && supabase.channel) {
        const userId=session().user.id;
        if(userNotificationRealtimeKey!==userId){
          if(userNotificationRealtimeChannel)supabase.removeChannel(userNotificationRealtimeChannel);
          userNotificationRealtimeKey=userId;
          userNotificationRealtimeChannel=supabase.channel('user-notifications-'+userId)
            .on('postgres_changes',{event:'*',schema:'public',table:'user_notifications',filter:'recipient_id=eq.'+userId},()=>{
              if(activeTab==='notifications')renderTab('notifications');
              if(onNotificationChange)onNotificationChange();
            }).subscribe();
        }
      }
      const title = role==='admin' ? 'لوحة تحكم المدير' : role==='merchant' ? 'لوحة التاجر' : 'حساب المستخدم';
      const subtitle = role==='admin' ? 'إدارة المنصة والكتالوج والأسعار والطلبات' : role==='merchant' ? 'إدارة متاجرك وعروضك وأسعارك' : 'إعدادات حسابك وطلباتك في جوال سوريا';
      const availableTabs=tabsFor();
      setPage(title,subtitle,availableTabs,availableTabs.some(item=>item[0]===initialTab)?initialTab:'overview');
      if (primaryAdminIssue) $('accountSubtitle').textContent = subtitle + ' — تنبيه: ' + primaryAdminIssue;
    } catch (error) { fail(root(),error); }
  }
  async function renderTab(tab, feedback) {
    const target = root();
    target.innerHTML = '<div class="empty">جارٍ تحميل القسم…</div>';
    let loadError = null;
    try {
      if (role==='admin') {
        if (tab==='overview') return await adminOverview(target);
        if (tab==='reports') return await adminReports(target);
        if (tab==='notifications') return await adminNotifications(target);
        if (tab==='admins' && primaryAdmin) return await adminManagers(target);
        if (tab==='users') return await adminUsers(target);
        if (tab==='allOrders') return await adminOrders(target);
        if (tab==='reviews') return await adminReviews(target);
        if (tab==='audit' && primaryAdmin) return await adminAudit(target);
        if (tab==='homepage') return await adminHomepageFeatures(target);
        if (tab==='rates') return await adminRates(target);
        if (tab==='merchantApplications') return await adminMerchantApplications(target);
        if (tab==='requests') return await adminRequests(target);
        if (tab==='products') return await adminProducts(target);
        if (tab==='shops') return await adminShops(target);
        if (tab==='payments' && primaryAdmin) return await adminPaymentRequests(target);
        if (tab==='finance' && primaryAdmin) return await adminFinance(target);
        if (tab==='paymentSettings') return await adminPaymentSettings(target);
        if (tab==='categories') return await adminTaxonomy(target);
        if (tab==='operators') return await adminOperators(target);
      }
      if (role==='customer' && tab==='overview') return await customerOverview(target);
      if (role!=='admin' && tab==='notifications') return await userNotifications(target);
      if (role==='customer' && tab==='orders') return await customerOrders(target);
      if (role==='customer' && tab==='merchantApplication') return await customerMerchantApplication(target);
      if (role==='merchant') {
        if (tab==='overview') return await merchantOverview(target);
        if (tab==='notifications') return await userNotifications(target);
        if (tab==='orders') return await merchantOrders(target);
        if (tab==='shops') return await merchantShops(target);
        if (tab==='subscriptions') return await merchantSubscriptions(target);
        if (tab==='offers') return await merchantOffers(target);
        if (tab==='requests') return await userRequests(target);
      }
      if (tab==='profile') return await profilePanel(target);
    } catch (error) {
      loadError = error;
      fail(target,error);
    } finally {
      if (feedback && !loadError) {
        const message = typeof feedback === 'string' ? feedback : feedback.message;
        const type = typeof feedback === 'string' ? 'ok' : (feedback.type || 'ok');
        if (message) target.insertAdjacentHTML('afterbegin',note(message,type));
      }
    }
  }

  async function profilePanel(target) {
    const [govResult] = await Promise.all([
      query(supabase.from('governorates').select('id,name_ar').order('id'))
    ]);
    const p=profile()||{};
    const savedLocation=p.preferred_location_label||'لا يوجد موقع محفوظ حالياً';
    target.innerHTML=shell('تغيير كلمة المرور','أدخل كلمة المرور الحالية للتحقق من هويتك، ثم اختر كلمة مرور جديدة.',
      '<form id="dashPasswordForm" class="formgrid">'+
      field('كلمة المرور الحالية','dpCurrentPassword','password','','autocomplete="current-password" required')+
      field('كلمة المرور الجديدة','dpNewPassword','password','','autocomplete="new-password" minlength="8" required')+
      field('تأكيد كلمة المرور الجديدة','dpConfirmPassword','password','','autocomplete="new-password" minlength="8" required')+
      '<div class="full"><button class="btn" type="submit">تحديث كلمة المرور</button><span id="dpPasswordMessage" role="status" aria-live="polite"></span></div></form>')+shell('الملف الشخصي','تعديل بيانات الحساب والموقع المحفوظ وتفضيلات عرض الأسعار',
      '<form id="dashProfile" class="formgrid">'+
      field('الاسم الكامل','dpName','text',p.display_name,'required')+
      field('رقم الهاتف','dpPhone','tel',p.phone)+
      '<div class="full"><div class="dash-heading"><div><strong>موقعك المحفوظ</strong><div class="muted" id="dpLocationSummary">'+esc(savedLocation)+(p.preferred_location_source==='gps'?' · محدد عبر GPS':p.preferred_area_id?' · محدد من القوائم':'')+'</div></div><button class="btn ghost" type="button" id="dpUseGps">◎ تحديد موقعي الحالي</button></div>'+
      '<div class="formgrid">'+
      '<div><label class="label" for="dpGov">المحافظة</label><select class="field" id="dpGov"><option value="">اختر المحافظة</option>'+options(govResult.data||[],'id','name_ar',p.governorate_id)+'</select></div>'+
      '<div><label class="label" for="dpDistrict">المنطقة / المدينة</label><select class="field" id="dpDistrict" disabled><option value="">اختر المنطقة/المدينة</option></select></div>'+
      '<div><label class="label" for="dpSubdistrict">الناحية / البلدة</label><select class="field" id="dpSubdistrict" disabled><option value="">اختر الناحية/البلدة (اختياري)</option></select></div>'+
      '</div><div class="muted" id="dpLocationMessage" role="status" style="margin-top:8px">اختر المحافظة والمنطقة، ويمكنك تحديد الناحية أو البلدة إن توفرت.</div></div>'+
      '<div><label class="label">عملة عرض الأسعار</label><select class="field" id="dpCurrency"><option value="USD" '+(p.preferred_currency!=='SYP'?'selected':'')+'>الدولار الأمريكي</option><option value="SYP" '+(p.preferred_currency==='SYP'?'selected':'')+'>الليرة السورية</option></select></div>'+
      '<div class="full"><button class="btn" type="submit">حفظ التغييرات</button><span id="dpMessage" role="status" aria-live="polite"></span></div></form>');

    const gov=$('dpGov'),district=$('dpDistrict'),subdistrict=$('dpSubdistrict'),locationMessage=$('dpLocationMessage');
    async function loadDistricts(governorateId,selectedId) {
      district.innerHTML='<option value="">اختر المنطقة/المدينة</option>';
      subdistrict.innerHTML='<option value="">اختر الناحية/البلدة (اختياري)</option>';
      district.disabled=!governorateId;subdistrict.disabled=true;
      if(!governorateId)return;
      const result=await query(supabase.from('syrian_admin_areas').select('id,name_ar').eq('governorate_id',governorateId).eq('level','district').order('name_ar'));
      district.innerHTML+= options(result.data||[],'id','name_ar',selectedId);
      if(selectedId)district.value=String(selectedId);
    }
    async function loadSubdistricts(districtId,selectedId) {
      subdistrict.innerHTML='<option value="">اختر الناحية/البلدة (اختياري)</option>';
      subdistrict.disabled=!districtId;
      if(!districtId)return;
      const result=await query(supabase.from('syrian_admin_areas').select('id,name_ar').eq('parent_id',districtId).eq('level','subdistrict').order('name_ar'));
      subdistrict.innerHTML+= options(result.data||[],'id','name_ar',selectedId);
      if(selectedId)subdistrict.value=String(selectedId);
    }
    if(p.governorate_id) {
      let selectedDistrict=null,selectedSubdistrict=null;
      if(p.preferred_area_id) {
        const areaResult=await query(supabase.from('syrian_admin_areas').select('id,parent_id,level').eq('id',p.preferred_area_id).maybeSingle());
        const area=areaResult.data;
        if(area){selectedDistrict=area.level==='district'?area.id:area.parent_id;selectedSubdistrict=area.level==='subdistrict'?area.id:null;}
      }
      await loadDistricts(p.governorate_id,selectedDistrict);
      if(selectedDistrict)await loadSubdistricts(selectedDistrict,selectedSubdistrict);
    }
    gov.addEventListener('change',async()=>{
      try{await loadDistricts(gov.value);locationMessage.textContent=gov.value?'اختر المنطقة/المدينة ثم الناحية إن وجدت.':'لم يتم تغيير الموقع المحفوظ بعد.';}
      catch(error){locationMessage.textContent=error.message||'تعذر تحميل المناطق.';}
    });
    district.addEventListener('change',async()=>{
      try{await loadSubdistricts(district.value);locationMessage.textContent=district.value?'يمكنك اختيار ناحية أو بلدة، أو تركها فارغة.':'';}
      catch(error){locationMessage.textContent=error.message||'تعذر تحميل النواحي.';}
    });

    $('dpUseGps').addEventListener('click',async()=>{
      const button=$('dpUseGps');button.disabled=true;locationMessage.textContent='جارٍ تحديد موقعك الحالي…';
      try{
        if(!navigator.geolocation)throw new Error('المتصفح لا يدعم تحديد الموقع.');
        const position=await new Promise((resolve,reject)=>navigator.geolocation.getCurrentPosition(resolve,error=>{
          const messages={1:'لم تسمح بالوصول إلى الموقع. فعّل إذن الموقع ثم أعد المحاولة.',2:'تعذر تحديد موقعك حالياً. تحقق من GPS واتصال الجهاز.',3:'استغرق تحديد الموقع وقتاً طويلاً. أعد المحاولة.'};
          reject(new Error(messages[error.code]||'تعذر تحديد موقعك.'));
        },{enableHighAccuracy:false,timeout:15000,maximumAge:120000}));
        const lat=Number(position.coords.latitude),lng=Number(position.coords.longitude);
        const saved=await supabase.from('profiles').update({
          preferred_latitude:lat,preferred_longitude:lng,preferred_location_label:'موقعي الحالي',
          preferred_location_source:'gps',preferred_area_id:null,governorate_id:null
        }).eq('id',session().user.id);
        if(saved.error)throw saved.error;
        await refreshUser();
        renderTab('profile','تم حفظ موقعك الحالي في الملف الشخصي.');
      }catch(error){locationMessage.textContent=error.message||'تعذر حفظ الموقع الحالي.';button.disabled=false;}
    });

    $('dashProfile').addEventListener('submit',async event=>{
      event.preventDefault();
      const button=event.submitter;button.disabled=true;
      const patch={display_name:$('dpName').value.trim(),phone:$('dpPhone').value.trim(),preferred_currency:$('dpCurrency').value};
      if(gov.value){
        if(!district.value){$('dpMessage').innerHTML=note('اختر المنطقة/المدينة لإكمال تحديد الموقع.','error');button.disabled=false;return;}
        const areaId=subdistrict.value||district.value;
        const areaResult=await supabase.from('syrian_admin_areas').select('id,name_ar,latitude,longitude').eq('id',areaId).single();
        if(areaResult.error||!areaResult.data){$('dpMessage').innerHTML=note('تعذر قراءة إحداثيات المنطقة المحددة.','error');button.disabled=false;return;}
        const govName=gov.selectedOptions[0].textContent,districtName=district.selectedOptions[0].textContent;
        const label=[govName,districtName,subdistrict.value?subdistrict.selectedOptions[0].textContent:null].filter(Boolean).join('، ');
        patch.governorate_id=Number(gov.value);
        patch.preferred_area_id=areaId;
        patch.preferred_latitude=Number(areaResult.data.latitude);
        patch.preferred_longitude=Number(areaResult.data.longitude);
        patch.preferred_location_label=label;
        patch.preferred_location_source='manual';
      }
      const result=await supabase.from('profiles').update(patch).eq('id',session().user.id);
      $('dpMessage').innerHTML=note(result.error?.message||'تم حفظ بيانات الحساب والموقع.',''+(result.error?'error':'ok'));
      button.disabled=false;
      if(!result.error)await refreshUser();
    });

    $('dashPasswordForm').addEventListener('submit',async event=>{
      event.preventDefault();
      const button=event.submitter,message=$('dpPasswordMessage');
      const currentPassword=$('dpCurrentPassword').value;
      const newPassword=$('dpNewPassword').value;
      const confirmPassword=$('dpConfirmPassword').value;
      message.innerHTML='';
      if(newPassword.length<8){message.innerHTML=note('يجب أن تتكون كلمة المرور الجديدة من 8 أحرف على الأقل.','error');return;}
      if(newPassword!==confirmPassword){message.innerHTML=note('تأكيد كلمة المرور غير مطابق.','error');return;}
      if(currentPassword===newPassword){message.innerHTML=note('اختر كلمة مرور مختلفة عن الحالية.','error');return;}
      button.disabled=true;button.textContent='جارٍ تحديث كلمة المرور…';
      try{
        const email=session()?.user?.email;
        if(!email)throw new Error('تعذر تحديد البريد الإلكتروني للحساب. سجّل الدخول مجدداً ثم حاول.');
        const verified=await supabase.auth.signInWithPassword({email,password:currentPassword});
        if(verified.error)throw new Error('كلمة المرور الحالية غير صحيحة.');
        const updated=await supabase.auth.updateUser({password:newPassword});
        if(updated.error)throw updated.error;
        $('dpCurrentPassword').value='';$('dpNewPassword').value='';$('dpConfirmPassword').value='';
        message.innerHTML=note('تم تغيير كلمة المرور بنجاح. استخدم كلمة المرور الجديدة في تسجيل الدخول القادم.','ok');
      }catch(error){message.innerHTML=note(error.message||'تعذر تغيير كلمة المرور.','error');}
      finally{button.disabled=false;button.textContent='تحديث كلمة المرور';}
    });
  }

  async function customerMerchantApplication(target) {
    const result=await query(supabase.from('merchant_applications')
      .select('id,requested_shop_name,contact_phone,city,address,description,status,admin_note,created_at,reviewed_at')
      .eq('user_id',session().user.id).order('created_at',{ascending:false}).limit(20));
    const latest=result.data[0];
    const statusLabel={pending:'طلبك قيد المراجعة',approved:'تمت الموافقة على طلبك',rejected:'تم رفض الطلب'};
    let body='';
    if(latest && latest.status!=='rejected'){
      body=note(statusLabel[latest.status]+' — '+esc(latest.requested_shop_name),'ok')+
        '<p class="muted">تاريخ الإرسال: '+dateText(latest.created_at)+'</p>'+
        (latest.admin_note?'<p>ملاحظة الإدارة: '+esc(latest.admin_note)+'</p>':'')+
        (latest.status==='pending'?'<p class="muted">ستبقى صلاحيات الحساب كمستخدم عادي حتى انتهاء المراجعة.</p>':'');
    } else {
      body=(latest?.admin_note?note('ملاحظة الإدارة على الطلب السابق: '+latest.admin_note,'error'):'')+
        '<form id="merchantApplicationForm" class="formgrid">'+
        field('اسم المتجر المقترح','maShopName','text',latest?.requested_shop_name||'','required maxlength="120" minlength="2"')+
        field('رقم الهاتف للتواصل','maPhone','tel',profile()?.phone||latest?.contact_phone||'','required minlength="5" maxlength="30"')+
        field('المدينة','maCity','text',latest?.city||'','maxlength="120"')+
        field('العنوان','maAddress','text',latest?.address||'','maxlength="250"')+
        '<div class="full"><label class="label" for="maDescription">نبذة عن المتجر (اختياري)</label><textarea class="field" id="maDescription" rows="3" maxlength="1000">'+esc(latest?.description||'')+'</textarea></div>'+
        '<div class="full"><button class="btn" type="submit">إرسال طلب حساب التاجر</button><div id="maMessage" role="status" aria-live="polite"></div></div></form>';
    }
    target.innerHTML=shell('طلب حساب تاجر','يمكنك استخدام جوال سوريا كمستخدم عادي. تفعيل لوحة التاجر وإنشاء المتاجر يتطلب موافقة الإدارة.',body)+
      (result.data.length?shell('سجل طلباتك','', '<div class="dash-list">'+result.data.map(item=>'<div class="dash-row"><div><strong>'+esc(item.requested_shop_name)+'</strong><div class="muted">'+dateText(item.created_at)+'</div>'+(item.admin_note?'<p class="muted">ملاحظة الإدارة: '+esc(item.admin_note)+'</p>':'')+'</div><span class="tag">'+statusLabel[item.status]+'</span></div>').join('')+'</div>'):'');
    const form=$('merchantApplicationForm');
    form?.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]');button.disabled=true;
      const saved=await supabase.rpc('submit_merchant_application',{
        p_shop_name:$('maShopName').value.trim(),
        p_contact_phone:$('maPhone').value.trim(),
        p_governorate_id:null,
        p_city:$('maCity').value.trim()||null,
        p_address:$('maAddress').value.trim()||null,
        p_description:$('maDescription').value.trim()||null
      });
      if(saved.error){$('maMessage').innerHTML=note(saved.error.message,'error');button.disabled=false;return;}
      renderTab('merchantApplication','تم إرسال طلب حساب التاجر بنجاح، وستبقى صلاحياتك كمستخدم حتى موافقة الإدارة.');
    });
  }

  async function customerOverview(target) {
    const orders=await query(supabase.from('orders').select('id,status').eq('buyer_id',session().user.id));
    target.innerHTML=shell('مرحباً '+esc(profile()?.display_name||session().user.email),'هذه مساحتك الشخصية في جوال سوريا.',
      stats([stat(orders.data.length,'طلبات المتاجر')])+
      '<div class="dash-actions"><button class="btn" id="customerOrdersGo" type="button">متابعة طلباتي من المتاجر</button><button class="btn ghost" id="customerProfile" type="button">تعديل الملف الشخصي</button></div>'+
      '<p class="muted">يمكنك تصفح المنتجات والمتاجر وإرسال طلبات الشراء إلى المتاجر بعد تسجيل الدخول.</p>');
    $('customerOrdersGo').onclick=()=>selectTab('orders');$('customerProfile').onclick=()=>selectTab('profile');
  }

  async function customerOrders(target) {
    const result=await query(supabase.from('orders').select('id,order_code,status,customer_name,customer_phone,customer_note,merchant_note,total_usd,created_at,updated_at,status_updated_at,shop_id,shops(name,address,city,area),order_items(id,product_id,product_name,variant_label,quantity,unit_price_usd,line_total_usd)').eq('buyer_id',session().user.id).order('created_at',{ascending:false}).limit(100));
    const orders=result.data||[],ids=orders.map(x=>x.id);
    watchOrderUpdates('buyer_id');
    const reviewResult=ids.length?await query(supabase.rpc('get_my_order_reviews',{p_order_ids:ids})):{data:[]};
    const reviewRows=reviewResult.data||[];
    const historyResult=ids.length?await query(supabase.from('order_status_history').select('order_id,old_status,new_status,note,created_at').in('order_id',ids).order('created_at',{ascending:true})):{data:[]};
    const historyByOrder={};
    (historyResult.data||[]).forEach(event=>{(historyByOrder[event.order_id]||(historyByOrder[event.order_id]=[])).push(event);});
    const orderProgressHtml=(order,events=[])=>{
      const rows=events.length?events:[{new_status:order.status,note:order.merchant_note,created_at:order.status_updated_at||order.updated_at||order.created_at}];
      return '<div class="order-history">'+rows.map(event=>'<div class="order-history-event"><span class="order-history-dot"></span><div><strong>'+esc(orderStatusText(event.new_status))+'</strong><time>'+dateText(event.created_at)+'</time>'+(event.note?'<p>'+esc(event.note)+'</p>':'')+'</div></div>').join('')+'</div>';
    };
    const ratingOptions='<option value="">التقييم</option><option value="5">★★★★★ ممتاز</option><option value="4">★★★★ جيد جداً</option><option value="3">★★★ جيد</option><option value="2">★★ مقبول</option><option value="1">★ ضعيف</option>';
    const reviewForm=(order,item,kind)=>{
      const existing=reviewRows.find(r=>r.order_id===order.id&&(kind==='shop'?r.product_id===null&&r.order_item_id===null:r.order_item_id===item.id));
      const title=kind==='shop'?'تقييم المتجر':'تقييم '+esc(item.product_name);
      if(existing)return '<div class="muted">✓ '+title+': '+('★'.repeat(Number(existing.rating)))+' ('+existing.rating+'/5)</div>';
      return '<form class="purchase-review-form" data-review-kind="'+kind+'" data-order-id="'+order.id+'" data-shop-id="'+order.shop_id+'" data-item-id="'+(item?.id||'')+'" data-product-id="'+(item?.product_id||'')+'"><strong>'+title+'</strong><div class="review-form-row"><select class="field" name="rating" required>'+ratingOptions+'</select><input class="field" name="comment" maxlength="500" placeholder="ملاحظة قصيرة (اختياري)"><button class="btn" type="submit">إرسال التقييم</button></div><span class="muted" role="status"></span></form>';
    };
    const cards=orders.map(order=>{
      const items=(order.order_items||[]).map(item=>'<div class="muted">'+esc(item.product_name)+(item.variant_label?' · '+esc(item.variant_label):'')+' — '+Number(item.quantity)+' × '+money(item.unit_price_usd)+'</div>').join('');
      const reviewPanel=order.status==='completed'?'<div class="purchase-reviews"><strong>شارك تجربتك — التقييم متاح بعد اكتمال الطلب</strong>'+reviewForm(order,null,'shop')+(order.order_items||[]).filter(item=>item.product_id).map(item=>reviewForm(order,item,'product')).join('')+'</div>':'';
      return '<article class="dash-row" style="align-items:flex-start"><div style="flex:1;min-width:0"><strong>'+esc(order.order_code)+' · '+esc(order.shops?.name||'متجر')+'</strong><div class="muted">'+dateText(order.created_at)+' · '+esc(order.shops?.address||[order.shops?.city,order.shops?.area].filter(Boolean).join('، ')||'')+'</div>'+orderProgressHtml(order,historyByOrder[order.id]||[])+items+'<p>الإجمالي المسجل: <strong>'+money(order.total_usd)+'</strong></p>'+(order.customer_note?'<p class="muted">ملاحظتك: '+esc(order.customer_note)+'</p>':'')+(order.merchant_note?'<p class="muted">رد المتجر: '+esc(order.merchant_note)+'</p>':'')+(order.status==='pending'?'<button class="btn danger" data-cancel-order="'+order.id+'">إلغاء الطلب</button>':'')+reviewPanel+'</div><span class="tag">'+orderStatusText(order.status)+'</span></article>';
    }).join('');
    target.innerHTML=shell('طلباتي من المتاجر','تظهر هنا الطلبات التي أرسلتها إلى المتاجر وحالتها الحالية. تتحدث الحالة تلقائياً عند وصول تحديث من المتجر.',
      cards?'<div class="dash-list">'+cards+'</div>':'<div class="empty">لم ترسل أي طلب إلى متجر حتى الآن. افتح تفاصيل منتج ثم اختر «اطلب من المتجر».</div>');
    target.querySelectorAll('[data-cancel-order]').forEach(button=>button.addEventListener('click',async()=>{
      if(!confirm('هل تريد إلغاء هذا الطلب؟'))return;
      button.disabled=true;
      const updated=await supabase.rpc('customer_cancel_shop_order',{p_order_id:button.dataset.cancelOrder});
      if(updated.error){alert(updated.error.message);button.disabled=false;}else renderTab('orders','تم تحديث الطلب بنجاح.');
    }));
    target.querySelectorAll('.purchase-review-form').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]')||form.querySelector('button');
      const message=form.querySelector('[role="status"]'),rating=Number(form.elements.rating.value);
      if(!rating){message.textContent='اختر عدد النجوم أولاً.';return;}
      button.disabled=true;message.textContent='جارٍ إرسال التقييم…';
      const kind=form.dataset.reviewKind;
      const payload={order_id:form.dataset.orderId,reviewer_id:session().user.id,shop_id:form.dataset.shopId,product_id:kind==='product'?form.dataset.productId:null,order_item_id:kind==='product'?form.dataset.itemId:null,rating,comment:form.elements.comment.value.trim()||null};
      const saved=await supabase.from('product_shop_reviews').insert(payload);
      if(saved.error){message.textContent=saved.error.code==='23505'?'سبق أن قيّمت هذا العنصر.':saved.error.message;button.disabled=false;return;}
      renderTab('orders','تم تسجيل تقييمك، شكراً لمشاركة تجربتك.');
    }));
  }

  async function userRequests(target) {
    if(role!=='merchant') throw new Error('هذه الخدمة مخصصة لحسابات التجار فقط.');
    const [cats,requests] = await Promise.all([
      query(supabase.from('categories').select('id,name_ar').order('sort_order')),
      query(supabase.from('product_requests').select('id,product_name,brand_name,details,status,admin_note,created_at,reviewed_at').eq('requested_by',session().user.id).order('created_at',{ascending:false}))
    ]);
    target.innerHTML =
      shell('طلب إضافة منتج إلى الكتالوج','هذه الخدمة مخصصة للتجار. إذا لم تجد المنتج في الكتالوج، أرسل طلباً للإدارة لمراجعته.',
        '<form id="dashRequest" class="formgrid">'+field('اسم المنتج','drName','text','','required')+
        '<div><label class="label">القسم</label><select class="field" id="drCategory" required><option value="">اختر القسم</option>'+options(cats.data||[],'id','name_ar')+'</select></div>'+
        field('العلامة التجارية','drBrand')+field('الموديل / التفاصيل','drDetails')+
        '<div class="full"><button class="btn" type="submit">إرسال الطلب</button><span id="drMessage" role="status" aria-live="polite"></span></div></form>')+
      shell('سجل طلباتي','يمكنك متابعة حالة مراجعة طلبات المنتجات وملاحظات الإدارة.',
        requests.data?.length?'<div class="dash-list">'+requests.data.map(item=>'<article class="dash-row"><div><strong>'+esc(item.product_name)+'</strong><div class="muted">'+esc(item.brand_name||'بدون علامة محددة')+' · '+dateText(item.created_at)+'</div>'+(item.admin_note?'<p class="muted">ملاحظة الإدارة: '+esc(item.admin_note)+'</p>':'')+'</div><span class="tag">'+statusText(item.status)+'</span></article>').join('')+'</div>':'<div class="empty">لا توجد طلبات مسجلة حتى الآن.</div>');
    const form=$('dashRequest');
    form.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]');
      const message=$('drMessage');
      const productName=$('drName').value.trim();
      const categoryValue=$('drCategory').value;
      if(!productName || !categoryValue){
        message.innerHTML=note('يرجى إدخال اسم المنتج واختيار القسم.','error');
        return;
      }
      button.disabled=true;
      button.textContent='جارٍ إرسال الطلب…';
      message.innerHTML='';
      try {
        const currentSession=session();
        if(!currentSession?.user?.id) throw new Error('انتهت جلسة الدخول. سجّل الدخول مجدداً ثم أعد المحاولة.');
        const result=await supabase.from('product_requests').insert({
          requested_by:currentSession.user.id,
          product_name:productName,
          category_id:Number(categoryValue),
          brand_name:$('drBrand').value.trim()||null,
          details:$('drDetails').value.trim()||null
        }).select('id,status').single();
        if(result.error) throw result.error;
        await renderTab('requests','تم إرسال طلب المنتج إلى الإدارة للمراجعة.');
      } catch(error) {
        message.innerHTML=note('تعذر إرسال الطلب: '+(error?.message||'خطأ غير معروف'),'error');
        button.disabled=false;
        button.textContent='إرسال الطلب';
      }
    });
  }

  async function merchantOverview(target) {
    const [shops,offers,requests,orders]=await Promise.all([
      query(supabase.from('shops').select('id,status').eq('owner_id',session().user.id)),
      query(supabase.from('shop_products').select('id,is_active,price,shops!inner(owner_id)').eq('shops.owner_id',session().user.id)),
      query(supabase.from('product_requests').select('id,status').eq('requested_by',session().user.id)),
      query(supabase.from('orders').select('id,status').eq('seller_id',session().user.id))
    ]);
    target.innerHTML=shell('ملخص نشاط التاجر','نظرة سريعة على متاجرك وعروضك وطلبات العملاء.',
      stats([stat(shops.data.length,'إجمالي المتاجر'),stat(offers.data.length,'العروض المسجلة'),stat(orders.data.filter(x=>x.status==='pending').length,'طلبات عملاء جديدة'),stat(requests.data.filter(x=>x.status==='pending').length,'طلبات منتجات قيد المراجعة')])+
      '<div class="dash-actions"><button class="btn" id="quickOrders">طلبات العملاء</button><button class="btn ghost" id="quickShop">إدارة المتاجر</button><button class="btn ghost" id="quickOffer">إضافة سعر</button><button class="btn ghost" id="quickRequest">طلب منتج</button></div>'+
      note('الأسعار تحفظ بالدولار. إدخال الليرة سيصبح متاحاً بعد تسجيل سعر صرف حقيقي من لوحة المدير.',''));
    $('quickOrders').onclick=()=>selectTab('orders');$('quickShop').onclick=()=>selectTab('shops'); $('quickOffer').onclick=()=>selectTab('offers'); $('quickRequest').onclick=()=>selectTab('requests');
  }

  async function merchantOrders(target) {
    const result=await query(supabase.from('orders').select('id,order_code,status,customer_name,customer_phone,customer_note,merchant_note,total_usd,created_at,status_updated_at,shops(name),order_items(product_name,variant_label,quantity,unit_price_usd,line_total_usd)').eq('seller_id',session().user.id).order('created_at',{ascending:false}).limit(100));
    watchOrderUpdates('seller_id');
    const orderIds=(result.data||[]).map(order=>order.id);
    const historyResult=orderIds.length?await query(supabase.from('order_status_history').select('order_id,old_status,new_status,note,created_at').in('order_id',orderIds).order('created_at',{ascending:true})):{data:[]};
    const historyByOrder={};
    (historyResult.data||[]).forEach(event=>{(historyByOrder[event.order_id]||(historyByOrder[event.order_id]=[])).push(event);});
    const orderProgressHtml=(order,events=[])=>{
      const rows=events.length?events:[{new_status:order.status,note:order.merchant_note,created_at:order.status_updated_at||order.created_at}];
      return '<div class="order-history">'+rows.map(event=>'<div class="order-history-event"><span class="order-history-dot"></span><div><strong>'+esc(orderStatusText(event.new_status))+'</strong><time>'+dateText(event.created_at)+'</time>'+(event.note?'<p>'+esc(event.note)+'</p>':'')+'</div></div>').join('')+'</div>';
    };
    const cards=result.data.map(order=>{
      const items=(order.order_items||[]).map(item=>'<div class="muted">'+esc(item.product_name)+(item.variant_label?' · '+esc(item.variant_label):'')+' — '+Number(item.quantity)+' × '+money(item.unit_price_usd)+'</div>').join('');
      const actions=order.status==='pending'
        ? '<button class="btn" data-order-status="accepted" data-order-id="'+order.id+'">قبول الطلب</button><button class="btn danger" data-order-status="rejected" data-order-id="'+order.id+'">رفض الطلب</button>'
        : order.status==='accepted' ? '<button class="btn" data-order-status="preparing" data-order-id="'+order.id+'">بدء التجهيز</button>'
        : order.status==='preparing' ? '<button class="btn" data-order-status="ready" data-order-id="'+order.id+'">جاهز للاستلام</button>'
        : order.status==='ready' ? '<button class="btn" data-order-status="completed" data-order-id="'+order.id+'">إتمام الطلب</button>' : '';
      const merchantNoteField=actions?'<label class="label" for="merchant-note-'+order.id+'">تحديث للعميل (اختياري)</label><textarea class="field" id="merchant-note-'+order.id+'" data-merchant-note="'+order.id+'" rows="2" maxlength="1000" placeholder="اكتب توضيحاً عن التوفر أو موعد التجهيز أو الاستلام"></textarea><small class="muted">إضافة ملاحظة جديدة تستبدل الملاحظة السابقة.</small>':'';
      return '<article class="dash-row" style="align-items:flex-start"><div style="flex:1;min-width:0"><strong>'+esc(order.order_code)+' · '+esc(order.shops?.name||'متجرك')+'</strong><div class="muted">'+dateText(order.created_at)+'</div>'+orderProgressHtml(order,historyByOrder[order.id]||[])+'<p>العميل: '+esc(order.customer_name)+' · <a href="tel:'+esc(order.customer_phone)+'">'+esc(order.customer_phone)+'</a></p>'+items+'<p>الإجمالي: <strong>'+money(order.total_usd)+'</strong></p>'+(order.customer_note?'<p class="muted">ملاحظة العميل: '+esc(order.customer_note)+'</p>':'')+(order.merchant_note?'<p class="muted">ملاحظتك السابقة: '+esc(order.merchant_note)+'</p>':'')+merchantNoteField+'<div class="dash-actions">'+actions+'</div></div><span class="tag">'+orderStatusText(order.status)+'</span></article>';
    }).join('');
    target.innerHTML=shell('طلبات العملاء','حدّث حالة الطلب بالتتابع حتى يعرف العميل ما يجري. تتحدث قائمة الطلبات تلقائياً عند وصول طلب جديد أو تغيير حالته.',
      cards?'<div class="dash-list">'+cards+'</div>':'<div class="empty">لا توجد طلبات عملاء حتى الآن.</div>');
    target.querySelectorAll('[data-order-status]').forEach(button=>button.addEventListener('click',async()=>{
      button.disabled=true;
      const noteField=target.querySelector('[data-merchant-note="'+button.dataset.orderId+'"]');
      const merchantNote=noteField?.value.trim()||null;
      const updated=await supabase.rpc('merchant_update_shop_order',{p_order_id:button.dataset.orderId,p_new_status:button.dataset.orderStatus,p_merchant_note:merchantNote});
      if(updated.error){alert(updated.error.message);button.disabled=false;}else renderTab('orders','تم تحديث الطلب بنجاح.');
    }));
  }
  function selectTab(tab) { const button=$('accountTabs').querySelector('[data-dash-tab="'+tab+'"]'); if(button)button.click(); }


  async function merchantSubscriptions(target) {
    const ownerId=session().user.id;
    const [shopsResult,settingsResult,requestsResult,subsResult]=await Promise.all([
      query(supabase.from('shops').select('id,name,status,is_demo').eq('owner_id',ownerId).is('parent_shop_id',null).eq('is_demo',false).order('created_at',{ascending:false})),
      query(supabase.from('subscription_payment_settings').select('shamcash_enabled,shamcash_wallet_number,shamcash_account_name,whatsapp_enabled,whatsapp_number,transfer_instructions,monthly_price_syp,yearly_price_syp').eq('id',1).single()),
      query(supabase.from('subscription_payment_requests').select('id,root_shop_id,plan_code,payment_method,status,amount_syp,transaction_reference,admin_note,created_at,subscription_id').eq('owner_id',ownerId).order('created_at',{ascending:false}).limit(100)),
      query(supabase.from('shop_subscriptions').select('root_shop_id,plan_code,status,starts_at,ends_at,is_current').eq('owner_id',ownerId).order('created_at',{ascending:false}))
    ]);
    const roots=shopsResult.data||[], settings=settingsResult.data||{}, requests=requestsResult.data||[], subs=subsResult.data||[];
    const planLabel=plan=>plan==='monthly'?'شهري (30 يوماً)':'سنوي (365 يوماً)';
    const statusLabel=status=>({pending_review:'بانتظار مراجعة التحويل',pending_contact:'بانتظار التواصل مع الإدارة',approved:'تم التفعيل',rejected:'مرفوض'}[status]||status);
    const priceFor=plan=>Number(plan==='monthly'?settings.monthly_price_syp:settings.yearly_price_syp);
    const moneySyp=value=>value?Number(value).toLocaleString('ar-SY',{maximumFractionDigits:2})+' ل.س':'يحدد بعد التواصل';
    const methodOptions=(settings.shamcash_enabled?'<option value="shamcash">تحويل عبر شام كاش</option>':'')+(settings.whatsapp_enabled?'<option value="whatsapp">التواصل عبر واتساب</option>':'');
    const rootOptions=roots.map(shop=>'<option value="'+esc(shop.id)+'">'+esc(shop.name)+'</option>').join('');
    const paymentInfo=()=>{
      const method=$('spMethod')?.value,plan=$('spPlan')?.value;
      if(!method||!plan){$('spPaymentInfo').innerHTML='<div class="muted">اختر نوع الاشتراك ووسيلة الدفع لعرض التعليمات.</div>';return;}
      if(method==='shamcash'){
        $('spPaymentInfo').innerHTML='<div class="notice"><strong>التحويل عبر شام كاش</strong><br>رقم المحفظة: '+esc(settings.shamcash_wallet_number||'غير محدد')+'<br>اسم صاحب المحفظة: '+esc(settings.shamcash_account_name||'غير محدد')+'<br>المبلغ المطلوب: <strong>'+moneySyp(priceFor(plan))+'</strong>'+(settings.transfer_instructions?'<br>'+esc(settings.transfer_instructions):'')+'</div>';
        $('spReferenceWrap').classList.remove('hidden');
      }else{
        $('spPaymentInfo').innerHTML='<div class="notice">تواصل مع الإدارة عبر واتساب لترتيب الدفع. رقم الإدارة: <strong>'+esc(settings.whatsapp_number||'غير محدد')+'</strong>'+(settings.transfer_instructions?'<br>'+esc(settings.transfer_instructions):'')+'</div>';
        $('spReferenceWrap').classList.add('hidden');
      }
    };
    const activeFor=rootId=>subs.find(x=>x.root_shop_id===rootId&&x.is_current&&['trialing','active'].includes(x.status)&&new Date(x.ends_at).getTime()>Date.now());
    const shopRows=roots.length?'<div class="dash-list">'+roots.map(shop=>{
      const sub=activeFor(shop.id);
      return '<div class="dash-row"><div><strong>'+esc(shop.name)+'</strong><div class="muted">'+(sub?(sub.plan_code==='trial'?'تجربة مجانية':'اشتراك '+(sub.plan_code==='monthly'?'شهري':'سنوي'))+' · ينتهي '+dateText(sub.ends_at):'لا يوجد اشتراك ساري')+'</div></div><span class="tag">'+(sub?'ساري':'غير مشترك')+'</span></div>';
    }).join('')+'</div>':'<div class="empty">أنشئ متجراً رئيسياً أولاً حتى تتمكن من طلب اشتراك له.</div>';
    const requestRows=requests.length?'<div class="dash-list">'+requests.map(req=>{
      const shop=roots.find(x=>x.id===req.root_shop_id);
      return '<div class="dash-row"><div><strong>'+esc(shop?.name||'متجر رئيسي')+' · '+planLabel(req.plan_code)+'</strong><div class="muted">'+dateText(req.created_at)+' · '+(req.payment_method==='shamcash'?'شام كاش':'واتساب')+' · '+moneySyp(req.amount_syp)+'</div>'+(req.transaction_reference?'<div class="muted">رقم العملية: '+esc(req.transaction_reference)+'</div>':'')+(req.admin_note?'<div class="muted">ملاحظة الإدارة: '+esc(req.admin_note)+'</div>':'')+'</div><span class="tag">'+statusLabel(req.status)+'</span></div>';
    }).join('')+'</div>':'<div class="empty">لا توجد طلبات اشتراك حتى الآن.</div>';
    const enabled=methodOptions.length>0;
    target.innerHTML=shell('طلب اشتراك لمتجر رئيسي','كل اشتراك يغطي المتجر الرئيسي وجميع فروعه. لا يتم التفعيل إلا بعد مراجعة الإدارة.',
      shopRows+
      (roots.length?'<form id="subscriptionRequestForm" class="formgrid" style="margin-top:18px">'+
        '<div><label class="label">المتجر الرئيسي</label><select class="field" id="spRoot" required>'+rootOptions+'</select></div>'+
        '<div><label class="label">نوع الاشتراك</label><select class="field" id="spPlan"><option value="monthly">شهري · 30 يوماً</option><option value="yearly">سنوي · 365 يوماً</option></select></div>'+
        '<div class="full"><label class="label">وسيلة الدفع</label><select class="field" id="spMethod" required>'+(enabled?methodOptions:'<option value="">لا توجد وسيلة دفع مفعلة حالياً</option>')+'</select></div>'+
        '<div class="full" id="spPaymentInfo"><div class="muted">اختر نوع الاشتراك ووسيلة الدفع لعرض التعليمات.</div></div>'+
        '<div class="full" id="spReferenceWrap"><label class="label" for="spReference">رقم عملية التحويل في شام كاش</label><input class="field" id="spReference" maxlength="120" placeholder="أدخل رقم العملية كما يظهر في إيصال التحويل"></div>'+
        '<div class="full"><button class="btn" type="submit" '+(enabled?'':'disabled')+'>إرسال طلب الاشتراك</button><span id="spMessage" role="status" aria-live="polite"></span></div></form>':'')+
      shell('سجل طلبات الاشتراك','تابع مراجعة طلباتك وقرارات الإدارة.',requestRows));
    if($('spMethod')){
      $('spMethod').addEventListener('change',paymentInfo);
      $('spPlan').addEventListener('change',paymentInfo);
      paymentInfo();
      $('subscriptionRequestForm').addEventListener('submit',async event=>{
        event.preventDefault();
        const button=event.submitter,message=$('spMessage'),method=$('spMethod').value;
        button.disabled=true;message.innerHTML='';
        const payload={owner_id:ownerId,root_shop_id:$('spRoot').value,plan_code:$('spPlan').value,payment_method:method,transaction_reference:method==='shamcash'?$('spReference').value.trim():null};
        const result=await supabase.from('subscription_payment_requests').insert(payload).select('id,status,whatsapp_number_snapshot').single();
        if(result.error){message.innerHTML=note('تعذر إرسال الطلب: '+result.error.message,'error');button.disabled=false;return;}
        if(method==='whatsapp'){
          const digits=String(result.data.whatsapp_number_snapshot||'').replace(/[^0-9]/g,'');
          const messageText=encodeURIComponent('مرحباً، أريد متابعة طلب الاشتراك رقم '+result.data.id+' في جوال سوريا. المتجر: '+$('spRoot').selectedOptions[0].text+'، الخطة: '+planLabel(payload.plan_code)+'.');
          const link=digits?'https://wa.me/'+digits+'?text='+messageText:null;
          message.innerHTML=note('تم تسجيل طلبك. لم يتم تفعيل الاشتراك بعد؛ أكمل التواصل مع الإدارة ثم تنتظر تأكيد الدفع.', 'ok')+(link?'<div><a class="btn" href="'+link+'" target="_blank" rel="noopener">فتح محادثة واتساب</a></div>':'');
        }else{
          message.innerHTML=note('تم إرسال رقم العملية إلى الإدارة. سيُفعّل الاشتراك بعد التحقق من وصول الحوالة.','ok');
        }
        button.disabled=false;
      });
    }
  }

  async function merchantShops(target) {
    const ownerId=session().user.id;
    const [govs,shops,requests,subscriptions]=await Promise.all([
      query(supabase.from('governorates').select('id,name_ar').order('name_ar')),
      query(supabase.from('shops').select('id,name,description,logo_url,address,city,area,location,governorate_id,status,is_verified,is_demo,parent_shop_id,root_shop_id,created_at').eq('owner_id',ownerId).order('created_at',{ascending:false})),
      query(supabase.from('shop_branch_requests').select('id,root_shop_id,status,city,area,address,admin_note,created_shop_id,created_at').eq('owner_id',ownerId).order('created_at',{ascending:false})),
      query(supabase.from('shop_subscriptions').select('id,root_shop_id,plan_code,status,starts_at,ends_at,is_current').eq('owner_id',ownerId).order('created_at',{ascending:false}))
    ]);
    const ownShops=shops.data||[];
    const branchRequests=requests.data||[];
    const allSubs=subscriptions.data||[];
    const currentSub=rootId=>allSubs.find(item=>item.root_shop_id===rootId&&item.is_current)||null;
    const isSubActive=sub=>!!sub&&['trialing','active'].includes(sub.status)&&new Date(sub.ends_at).getTime()>Date.now();
    const activeRoots=ownShops.filter(shop=>!shop.parent_shop_id&&!shop.is_demo&&shop.status==='active'&&isSubActive(currentSub(shop.id)));
    const contacts=ownShops.length
      ? await query(supabase.from('shop_contacts').select('id,shop_id,type,value,is_primary').in('shop_id',ownShops.map(x=>x.id)))
      : {data:[]};
    const contactRows=contacts.data||[];
    let map=null,pickerTarget=null;
    const pickerHtml='<div id="shopLocationPicker" class="shop-location-picker hidden"><div class="shop-map-toolbar"><strong>حرّك الخريطة حتى يصبح المؤشر فوق موقع الفرع أو المتجر</strong><span id="shopMapCoordinates" class="muted">لم يتم تحديد الموقع</span></div><div id="shopMapStage" class="shop-map-stage"><div id="shopLocationMap"></div><div class="shop-map-center-pin" aria-hidden="true">📍</div></div><div class="shop-map-actions"><button type="button" class="btn ghost" id="shopUseGps">تحديد موقعي الحالي</button><button type="button" class="btn" id="shopConfirmLocation">تأكيد هذا الموقع</button><button type="button" class="btn outline" id="shopCancelLocation">إلغاء</button></div><div id="shopMapMessage" class="muted"></div></div>';
    const closePicker=()=>{if(map){map.remove();map=null;}$('shopLocationPicker')?.classList.add('hidden');pickerTarget=null;};
    function openPicker(latId,lngId,statusId){
      if(!window.L){$('shopLocationPicker').classList.remove('hidden');$('shopMapMessage').textContent='تعذر تحميل الخريطة. تحقق من اتصال الإنترنت ثم أعد المحاولة.';return;}
      pickerTarget={latId,lngId,statusId};$('shopLocationPicker').classList.remove('hidden');
      if(map){map.remove();map=null;}
      const lat=Number($(latId).value),lng=Number($(lngId).value),hasPoint=$(latId).value!==''&&$(lngId).value!==''&&Number.isFinite(lat)&&Number.isFinite(lng);
      map=window.L.map('shopLocationMap').setView(hasPoint?[lat,lng]:[34.8,38.9],hasPoint?16:6);
      window.L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'&copy; OpenStreetMap'}).addTo(map);
      const updateCoords=()=>{const p=map.getCenter();$('shopMapCoordinates').textContent='خط العرض: '+p.lat.toFixed(6)+' · خط الطول: '+p.lng.toFixed(6);};
      map.on('move',updateCoords);map.on('moveend',updateCoords);map.on('click',e=>map.panTo(e.latlng));updateCoords();
      $('shopMapMessage').textContent='يمكنك تحريك الخريطة أو استخدام GPS، ثم تأكيد الموقع.';
      setTimeout(()=>map&&map.invalidateSize(),120);
    }
    const requestStatus=status=>status==='pending'?'بانتظار مراجعة المدير':status==='approved'?'تمت الموافقة':status==='rejected'?'مرفوض':'غير معروف';
    const shopCards=ownShops.length?'<div class="dash-list">'+ownShops.map(shop=>{
      const root=ownShops.find(item=>item.id===shop.root_shop_id)||shop;
      const sub=currentSub(root.id);
      const subLabel=isSubActive(sub)?(sub.plan_code==='trial'?'تجربة مجانية سارية':'اشتراك ساري'):sub?'الاشتراك منتهٍ أو غير نشط':'لا يوجد اشتراك ساري';
      const shopContacts=contactRows.filter(c=>c.shop_id===shop.id);
      const isBranch=!!shop.parent_shop_id;
      const gov=govs.data?.find(g=>String(g.id)===String(shop.governorate_id))?.name_ar||'محافظة غير محددة';
      return '<form class="dash-row shop-edit" data-shop="'+shop.id+'" data-has-location="'+(shop.location?'true':'false')+'"><div class="shop-edit-fields">'+
        '<div class="full"><strong>'+esc(shop.name)+'</strong> <span class="tag">'+(isBranch?'فرع تابع لـ '+esc(root.name):'متجر رئيسي')+'</span><div class="muted">'+(isBranch?'الفرع مشمول باشتراك المتجر الرئيسي.':'حالة الاشتراك: '+subLabel+(sub?' · حتى '+dateText(sub.ends_at):''))+'</div></div>'+
        (isBranch?'<div class="full muted">اسم الفرع مرتبط باسم المتجر الرئيسي ولا يمكن تغييره.</div>':field('اسم المتجر الرئيسي','sn'+shop.id,'text',shop.name,'required'))+
        '<div><label class="label">المحافظة</label><select class="field" id="sg'+shop.id+'" required>'+options(govs.data||[],'id','name_ar',shop.governorate_id)+'</select></div>'+
        field('المدينة','sc'+shop.id,'text',shop.city||'','required')+field('المنطقة / الحي','sar'+shop.id,'text',shop.area||'')+
        field('العنوان التفصيلي','sa'+shop.id,'text',shop.address||'','required')+
        field('رقم الهاتف','sphone'+shop.id,'tel',shopContacts.find(c=>c.type==='phone')?.value||'')+
        field('رقم واتساب','swhatsapp'+shop.id,'tel',shopContacts.find(c=>c.type==='whatsapp')?.value||'')+
        '<div class="full shop-logo-editor"><label class="label" for="slogo'+shop.id+'">صورة المتجر (غلاف البطاقة)</label><div class="shop-logo-editor-row">'+(shop.logo_url?'<img class="shop-logo-preview" id="slogoPreview'+shop.id+'" src="'+esc(shop.logo_url)+'" alt="صورة المتجر">':'<div class="shop-logo-preview shop-logo-empty" id="slogoPreview'+shop.id+'">🏪</div>')+'<div class="shop-logo-upload"><input class="field" type="file" id="slogo'+shop.id+'" accept="image/jpeg,image/png,image/webp"><small class="muted">JPG أو PNG أو WebP · حتى 3MB</small><span class="muted" id="slogoStatus'+shop.id+'" role="status"></span></div></div></div>'+
        '<div class="full"><label class="label">إحداثيات الموقع</label><input type="hidden" id="slat'+shop.id+'"><input type="hidden" id="slng'+shop.id+'"><button type="button" class="btn ghost" data-pick-location data-lat="slat'+shop.id+'" data-lng="slng'+shop.id+'" data-status="sstatus'+shop.id+'">تحديد / تحديث الموقع من الخريطة</button><div class="muted" id="sstatus'+shop.id+'">'+(shop.location?'يوجد موقع محفوظ. يمكنك تحديثه من الخريطة.':'هذا المتجر بلا إحداثيات حالياً؛ يجب تحديد موقعه قبل حفظ التعديلات.')+'</div></div>'+
        '<div class="full muted">الموقع: '+esc(gov)+' · '+esc([shop.city,shop.area,shop.address].filter(Boolean).join('، '))+' · الحالة: '+statusText(shop.status)+' · '+(shop.is_verified?'موثق':'غير موثق')+'</div>'+
        '<div class="full"><label class="label">الوصف</label><textarea class="field" id="sd'+shop.id+'" rows="2">'+esc(shop.description||'')+'</textarea></div></div><div><button class="btn ghost">حفظ التعديلات</button></div></form>';
    }).join('')+'</div>':'<div class="empty">لم تنشئ متجراً بعد.</div>';
    const branchForm=activeRoots.length
      ? '<form id="branchRequestForm" class="formgrid">'+
        '<div class="full"><label class="label">المتجر الرئيسي</label><select class="field" id="brRoot" required>'+options(activeRoots,'id','name')+'</select></div>'+
        '<div><label class="label">المحافظة</label><select class="field" id="brGov" required><option value="">اختر المحافظة</option>'+options(govs.data||[],'id','name_ar')+'</select></div>'+
        field('المدينة','brCity','text','','required')+field('المنطقة / الحي','brArea')+
        '<div class="full">'+field('العنوان التفصيلي / الشارع','brAddress','text','','required')+'</div>'+
        field('رقم الهاتف','brPhone','tel')+field('رقم واتساب','brWhatsapp','tel')+
        '<div class="full"><label class="label">موقع الفرع على الخريطة <span class="tag">مطلوب</span></label><input type="hidden" id="brLat"><input type="hidden" id="brLng"><button type="button" class="btn ghost" id="brPickLocation">اختيار موقع الفرع</button><div id="brLocationStatus" class="muted">لم يتم تأكيد الموقع بعد.</div></div>'+
        '<div class="full">'+field('وصف الفرع','brDescription','text','')+'</div>'+
        '<div class="full"><button class="btn">إرسال طلب إضافة فرع</button><span id="brMessage"></span></div></form>'
      : '<div class="notice">لا يوجد متجر رئيسي باشتراك ساري حالياً. يجب تفعيل تجربة أو اشتراك للمتجر الرئيسي قبل إرسال طلب إضافة فرع.</div>';
    const requestCards=branchRequests.length?'<div class="dash-list">'+branchRequests.map(req=>{
      const root=ownShops.find(shop=>shop.id===req.root_shop_id);
      return '<div class="dash-row"><div><strong>'+esc(root?.name||'المتجر الرئيسي')+' — طلب فرع</strong><div class="muted">'+esc([req.city,req.area,req.address].filter(Boolean).join('، '))+'</div><div class="muted">أرسل في '+dateText(req.created_at)+'</div>'+(req.admin_note?'<div class="muted">ملاحظة المدير: '+esc(req.admin_note)+'</div>':'')+'</div><span class="tag">'+requestStatus(req.status)+'</span></div>';
    }).join('')+'</div>':'<div class="empty">لا توجد طلبات فروع حتى الآن.</div>';
    target.innerHTML=shell('إضافة متجر رئيسي جديد','أول متجر رئيسي يحصل على تجربة مجانية واحدة لمدة 90 يوماً. المتجر الرئيسي الإضافي يحتاج إلى اشتراك مستقل، ولا يظهر للعملاء قبل تفعيله.',
      '<form id="newShop" class="formgrid">'+field('اسم المتجر الرئيسي','msName','text','','required')+
      '<div><label class="label">المحافظة</label><select class="field" id="msGov" required><option value="">اختر المحافظة</option>'+options(govs.data||[],'id','name_ar')+'</select></div>'+
      field('المدينة','msCity','text','','required')+field('المنطقة / الحي','msArea')+
      '<div class="full">'+field('العنوان التفصيلي / الشارع','msAddress','text','','required')+'</div>'+
      '<div class="full"><label class="label">موقع المتجر على الخريطة <span class="tag">مطلوب</span></label><input type="hidden" id="msLat"><input type="hidden" id="msLng"><button type="button" class="btn ghost" id="msPickLocation">اختيار الموقع من الخريطة</button><div id="msLocationStatus" class="muted">لم يتم تأكيد موقع المتجر بعد.</div></div>'+
      '<div class="full"><label class="label">وصف المتجر</label><textarea class="field" id="msDescription" rows="2"></textarea></div><div class="full"><button class="btn">إنشاء المتجر الرئيسي</button><span id="msMessage"></span></div></form>')+
      shell('طلب إضافة فرع','اسم الفرع يرث اسم المتجر الرئيسي تلقائياً، ولا يظهر للعملاء إلا بعد موافقة المدير.',branchForm)+
      pickerHtml+
      shell('متاجري وفروعي','كل فرع له موقع ووسائل تواصل وعروض مستقلة، لكنه مشمول باشتراك المتجر الرئيسي.',shopCards)+
      shell('طلبات الفروع','تابع حالة طلبات الفروع التي أرسلتها.',requestCards);
    $('msPickLocation').addEventListener('click',()=>openPicker('msLat','msLng','msLocationStatus'));
    $('brPickLocation')?.addEventListener('click',()=>openPicker('brLat','brLng','brLocationStatus'));
    target.querySelectorAll('[data-pick-location]').forEach(button=>button.addEventListener('click',()=>openPicker(button.dataset.lat,button.dataset.lng,button.dataset.status)));
    $('shopUseGps').addEventListener('click',()=>{
      if(!navigator.geolocation){$('shopMapMessage').textContent='المتصفح لا يدعم تحديد الموقع.';return;}
      $('shopMapMessage').textContent='جارٍ تحديد موقعك…';
      navigator.geolocation.getCurrentPosition(position=>{if(map){map.setView([position.coords.latitude,position.coords.longitude],17);$('shopMapMessage').textContent='تم تحديد موقعك. حرّك الخريطة قليلاً إذا لزم ثم أكد الموقع.';}},error=>{$('shopMapMessage').textContent=error.code===1?'لم تسمح للمتصفح بالوصول إلى موقعك. يمكنك اختيار الموقع يدوياً.':'تعذر تحديد الموقع حالياً. اختره يدوياً من الخريطة.';},{enableHighAccuracy:true,timeout:15000,maximumAge:60000});
    });
    $('shopConfirmLocation').addEventListener('click',()=>{
      if(!map||!pickerTarget){$('shopMapMessage').textContent='اختر موقعاً من الخريطة أولاً.';return;}
      const point=map.getCenter();$(pickerTarget.latId).value=point.lat.toFixed(7);$(pickerTarget.lngId).value=point.lng.toFixed(7);
      $(pickerTarget.statusId).textContent='تم تأكيد الموقع: '+point.lat.toFixed(5)+', '+point.lng.toFixed(5);closePicker();
    });
    $('shopCancelLocation').addEventListener('click',closePicker);
    $('newShop').addEventListener('submit',async event=>{
      event.preventDefault();const button=event.submitter;button.disabled=true;
      const lat=Number($('msLat').value),lng=Number($('msLng').value);
      if($('msLat').value===''||$('msLng').value===''||!Number.isFinite(lat)||!Number.isFinite(lng)||Math.abs(lat)>90||Math.abs(lng)>180){
        $('msMessage').innerHTML=note('يجب تحديد موقع المتجر وتأكيده على الخريطة قبل الإنشاء.','error');button.disabled=false;return;
      }
      const result=await supabase.from('shops').insert({owner_id:ownerId,name:$('msName').value.trim(),governorate_id:Number($('msGov').value),city:$('msCity').value.trim(),area:$('msArea').value.trim()||null,address:$('msAddress').value.trim(),location:'SRID=4326;POINT('+lng+' '+lat+')',description:$('msDescription').value.trim()||null}).select('id').single();
      if(result.error){$('msMessage').innerHTML=note(result.error.message,'error');button.disabled=false;return;}
      const sub=await supabase.from('shop_subscriptions').select('plan_code,status,ends_at').eq('root_shop_id',result.data.id).eq('is_current',true).maybeSingle();
      alert(sub.data?.plan_code==='trial'
        ? 'تم إنشاء المتجر الرئيسي وبدأت تجربتك المجانية لمدة 90 يوماً.'
        : 'تم إنشاء المتجر الرئيسي. يحتاج إلى تفعيل اشتراك من الإدارة قبل ظهوره للعملاء.');
      closePicker();renderTab('shops','تم إنشاء المتجر الرئيسي وتحديث قائمة المتاجر.');
    });
    $('branchRequestForm')?.addEventListener('submit',async event=>{
      event.preventDefault();const button=event.submitter;button.disabled=true;
      const latValue=$('brLat').value,lngValue=$('brLng').value,lat=Number(latValue),lng=Number(lngValue);
      if(!latValue||!lngValue||!Number.isFinite(lat)||!Number.isFinite(lng)||Math.abs(lat)>90||Math.abs(lng)>180){
        $('brMessage').innerHTML=note('يجب تحديد موقع الفرع وتأكيده على الخريطة.','error');button.disabled=false;return;
      }
      const result=await supabase.from('shop_branch_requests').insert({
        root_shop_id:$('brRoot').value,owner_id:ownerId,governorate_id:Number($('brGov').value),
        city:$('brCity').value.trim(),area:$('brArea').value.trim()||null,address:$('brAddress').value.trim(),
        location:'SRID=4326;POINT('+lng+' '+lat+')',description:$('brDescription').value.trim()||null,
        phone:$('brPhone').value.trim()||null,whatsapp:$('brWhatsapp').value.trim()||null
      }).select('id').single();
      if(result.error){$('brMessage').innerHTML=note(result.error.message,'error');button.disabled=false;return;}
      renderTab('shops','تم إرسال طلب إضافة الفرع، وسيظهر بعد مراجعة الإدارة والموافقة عليه.');
    });
    target.querySelectorAll('.shop-edit').forEach(form=>{
      const id=form.dataset.shop;
      const fileInput=$('slogo'+id);
      fileInput?.addEventListener('change',async()=>{
        const file=fileInput.files?.[0];if(!file)return;
        const status=$('slogoStatus'+id);
        if(!['image/jpeg','image/png','image/webp'].includes(file.type)){status.textContent='صيغة الصورة غير مدعومة.';fileInput.value='';return;}
        if(file.size>3*1024*1024){status.textContent='حجم الصورة يتجاوز 3MB.';fileInput.value='';return;}
        fileInput.disabled=true;status.textContent='جارٍ رفع الصورة…';
        const extension=file.type==='image/png'?'png':file.type==='image/webp'?'webp':'jpg';
        const path=ownerId+'/'+id+'/logo.'+extension;
        const uploaded=await supabase.storage.from('shop-images').upload(path,file,{cacheControl:'3600',upsert:true,contentType:file.type});
        if(uploaded.error){status.textContent='تعذر رفع الصورة: '+uploaded.error.message;fileInput.disabled=false;return;}
        const publicUrl=supabase.storage.from('shop-images').getPublicUrl(path).data.publicUrl;
        const saved=await supabase.from('shops').update({logo_url:publicUrl}).eq('id',id).eq('owner_id',ownerId);
        if(saved.error){status.textContent='تم رفع الصورة لكن تعذر حفظ رابطها: '+saved.error.message;fileInput.disabled=false;return;}
        const preview=$('slogoPreview'+id);
        if(preview){if(preview.tagName==='IMG')preview.src=publicUrl;else{const img=document.createElement('img');img.className='shop-logo-preview';img.id='slogoPreview'+id;img.alt='صورة المتجر';img.src=publicUrl;preview.replaceWith(img);}}
        const shop=ownShops.find(item=>item.id===id);if(shop)shop.logo_url=publicUrl;
        status.textContent='تم تحديث صورة المتجر بنجاح.';fileInput.disabled=false;
      });
      form.addEventListener('submit',async event=>{
      event.preventDefault();const id=form.dataset.shop,latValue=$('slat'+id).value,lngValue=$('slng'+id).value;
      const shop=ownShops.find(item=>item.id===id);
      const patch={address:$('sa'+id).value.trim(),city:$('sc'+id).value.trim(),area:$('sar'+id).value.trim()||null,governorate_id:Number($('sg'+id).value),description:$('sd'+id).value.trim()||null};
      if(!shop?.parent_shop_id)patch.name=$('sn'+id).value.trim();
      if((latValue===''||lngValue==='')&&form.dataset.hasLocation!=='true'){alert('يجب تحديد موقع المتجر على الخريطة قبل حفظه.');return;}
      if(latValue!==''&&lngValue!==''){const lat=Number(latValue),lng=Number(lngValue);if(!Number.isFinite(lat)||!Number.isFinite(lng)||Math.abs(lat)>90||Math.abs(lng)>180){alert('إحداثيات الموقع غير صحيحة.');return;}patch.location='SRID=4326;POINT('+lng+' '+lat+')';}
      const result=await supabase.from('shops').update(patch).eq('id',id);
      if(result.error){alert(result.error.message);return;}
      let contactError=null;
      for(const [type,value] of [['phone',$('sphone'+id).value.trim()],['whatsapp',$('swhatsapp'+id).value.trim()]]){
        const existing=contactRows.find(c=>c.shop_id===id&&c.type===type);
        let contactResult;
        if(value&&existing)contactResult=await supabase.from('shop_contacts').update({value,is_primary:true}).eq('id',existing.id);
        else if(value&&!existing)contactResult=await supabase.from('shop_contacts').insert({shop_id:id,type,value,is_primary:true});
        else if(!value&&existing)contactResult=await supabase.from('shop_contacts').delete().eq('id',existing.id);
        if(contactResult?.error){contactError=contactResult.error;break;}
      }
      if(contactError)alert('تم تحديث بيانات المتجر، لكن تعذر حفظ وسيلة تواصل: '+contactError.message);
      else {alert('تم تحديث بيانات المتجر ووسائل التواصل.');renderTab('shops','تم تحديث بيانات المتجر بنجاح.');}
      });
    });
  }

  async function merchantOffers(target) {
    const [shops,products,variants,offers]=await Promise.all([
      query(supabase.from('shops').select('id,name').eq('owner_id',session().user.id).order('name')),
      query(supabase.from('products').select('id,name,model').eq('status','approved').order('name').limit(500)),
      query(supabase.from('product_variants').select('id,product_id,label,storage_gb,ram_gb,color').order('label').limit(2000)),
      query(supabase.from('shop_products').select('id,shop_id,product_id,variant_id,price,availability,condition,note,is_active,shops!inner(owner_id,name),products(name,model),product_variants(label)').eq('shops.owner_id',session().user.id).order('created_at',{ascending:false}).limit(200))
    ]);
    const productVariants=variants.data||[];
    const variantsFor=productId=>productVariants.filter(v=>String(v.product_id)===String(productId));
    const variantLabel=v=>[v.label,v.storage_gb?v.storage_gb+'GB':'',v.ram_gb?'RAM '+v.ram_gb+'GB':'',v.color||''].filter(Boolean).join(' · ');
    target.innerHTML=shell('إضافة عرض جديد','اختر المنتج ثم النسخة المطابقة تماماً لما يتوفر لديك. إذا كان المنتج بلا متغيرات، يمكنك نشر عرض عام.', 
      (shops.data.length?'':'<div class="notice">أنشئ متجراً أولاً قبل إضافة العروض.</div>')+
      '<form id="newOffer" class="formgrid"><div><label class="label">المتجر</label><select class="field" id="moShop" required>'+options(shops.data||[],'id','name')+'</select></div><div class="full merchant-product-picker"><label class="label" for="moProductSearch">ابحث عن المنتج المعتمد</label><input class="field" id="moProductSearch" type="search" autocomplete="off" placeholder="اكتب اسم المنتج أو الموديل..." aria-controls="moProductResults"><input id="moProduct" type="hidden"><div id="moProductResults" class="merchant-product-results" role="listbox"></div><div id="moProductSelected" class="muted" aria-live="polite">لم يتم اختيار منتج بعد.</div></div>'+
      '<div id="moVariantWrap"><label class="label" for="moVariant">النسخة / المتغير</label><select class="field" id="moVariant"><option value="">اختر المنتج أولاً</option></select><small class="muted" id="moVariantHint">اختر المنتج لعرض نسخه المتاحة.</small></div>'+
      '<div><label class="label" for="moPrice">السعر بالدولار الأمريكي USD</label><input class="field" id="moPrice" type="number" min="0.01" step="0.01" required></div>'+
      '<div><label class="label">التوفر</label><select class="field" id="moAvailability"><option value="in_stock">متوفر</option><option value="low_stock">كمية محدودة</option><option value="out_of_stock">غير متوفر</option></select></div>'+
      '<div><label class="label">حالة المنتج</label><select class="field" id="moCondition"><option value="new">جديد</option><option value="used">مستعمل</option><option value="refurbished">مجدد</option></select></div>'+
      field('ملاحظة','moNote')+'<div class="full"><button class="btn" type="submit" '+(!shops.data.length?'disabled':'')+'>حفظ العرض</button><span id="moMessage"></span></div></form>'+
      note('أدخل السعر بالدولار الأمريكي فقط. يُحفظ السعر بالدولار، ويُحوّل تلقائياً عند عرضه للعميل الذي اختار الليرة السورية وفق سعر الصرف الإداري المعتمد.',''));
    target.insertAdjacentHTML('beforeend',shell('عروض متاجري','إدارة الأسعار والتوفر والنشر من جدول واحد، مع البحث وتقسيم النتائج إلى صفحات.',
      tableToolsMarkup('merchantOffersTools','ابحث باسم المنتج أو النسخة أو المتجر...')+
      (offers.data.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المنتج والنسخة</th><th>المتجر</th><th>السعر بالدولار</th><th>التوفر</th><th>النشر</th><th>حفظ</th></tr></thead><tbody>'+offers.data.map(item=>{
        const formId='offerEdit'+item.id;
        return '<tr data-page-row data-search="'+esc([item.products?.name,item.products?.model,item.shops?.name,item.product_variants?.label,item.condition].filter(Boolean).join(' ').toLowerCase())+'"><td><strong>'+esc(item.products?.name||'منتج')+' '+esc(item.products?.model||'')+'</strong><div class="muted">'+esc(item.product_variants?.label||'نسخة عامة / غير محددة')+' · '+statusText(item.condition)+'</div><form class="offer-edit" id="'+formId+'" data-offer="'+item.id+'"></form></td><td>'+esc(item.shops?.name||'')+'</td><td><input class="field" form="'+formId+'" id="op'+item.id+'" type="number" min="0.01" step="0.01" value="'+esc(item.price)+'" required style="min-width:105px"></td><td><select class="field" form="'+formId+'" id="oa'+item.id+'"><option value="in_stock" '+(item.availability==='in_stock'?'selected':'')+'>متوفر</option><option value="low_stock" '+(item.availability==='low_stock'?'selected':'')+'>كمية محدودة</option><option value="out_of_stock" '+(item.availability==='out_of_stock'?'selected':'')+'>غير متوفر</option></select></td><td><select class="field" form="'+formId+'" id="oi'+item.id+'"><option value="true" '+(item.is_active?'selected':'')+'>منشور</option><option value="false" '+(!item.is_active?'selected':'')+'>متوقف</option></select></td><td><button class="btn ghost" type="submit" form="'+formId+'">حفظ</button></td></tr>';
      }).join('')+'</tbody></table></div>':'<div class="empty">لا توجد عروض مسجلة حتى الآن.</div>')));
    bindTableTools(target,'merchantOffersTools');
    const productSelect=$('moProduct'),productSearch=$('moProductSearch'),productResults=$('moProductResults'),variantSelect=$('moVariant'),variantHint=$('moVariantHint');
    const renderProductMatches=()=>{
      const term=productSearch.value.trim().toLocaleLowerCase('ar');
      productSelect.value='';
      refreshVariantOptions();
      if(!term){productResults.innerHTML='<div class="muted">ابدأ بكتابة اسم المنتج أو الموديل.</div>';return;}
      const matches=products.data.filter(p=>(p.name+' '+(p.model||'')).toLocaleLowerCase('ar').includes(term)).slice(0,10);
      productResults.innerHTML=matches.length?matches.map(p=>'<button type="button" class="merchant-product-result" role="option" data-product-id="'+p.id+'"><strong>'+esc(p.name)+'</strong><small>'+esc(p.model||'بدون موديل')+'</small></button>').join(''):'<div class="muted">لا توجد منتجات مطابقة.</div>';
    };
    productSearch.addEventListener('input',renderProductMatches);
    productResults.addEventListener('click',event=>{
      const choice=event.target.closest('[data-product-id]');if(!choice)return;
      const product=products.data.find(p=>String(p.id)===String(choice.dataset.productId));if(!product)return;
      productSelect.value=product.id;productSearch.value=product.name+(product.model?' · '+product.model:'');
      productResults.innerHTML='';$('moProductSelected').textContent='المنتج المختار: '+product.name+(product.model?' · '+product.model:'');
      refreshVariantOptions();
    });
    productResults.innerHTML='<div class="muted">ابدأ بكتابة اسم المنتج أو الموديل.</div>';
    function refreshVariantOptions(){
      if(!productSelect.value){
        variantSelect.innerHTML='<option value="">اختر المنتج أولاً</option>';
        variantSelect.required=false;variantSelect.disabled=true;
        variantHint.textContent='اختر منتجاً من نتائج البحث لعرض نسخه المتاحة.';
        return;
      }
      const rows=variantsFor(productSelect.value);
      variantSelect.innerHTML=rows.length?'<option value="">اختر النسخة المطلوبة</option>'+rows.map(v=>'<option value="'+v.id+'">'+esc(variantLabel(v))+'</option>').join(''):'<option value="">عرض عام — لا توجد نسخ معرفة</option>';
      variantSelect.required=false;
      variantSelect.disabled=!rows.length;
      variantHint.textContent=rows.length?'هذا المنتج له '+rows.length+' نسخة. اختر النسخة المطابقة للسعر والمخزون.':'لا توجد نسخ معرفة لهذا المنتج؛ سيحفظ العرض على المنتج العام.';
    }
    productSelect.addEventListener('change',refreshVariantOptions);
    $('newOffer').addEventListener('submit',async event=>{
      event.preventDefault();
      const form=event.currentTarget;
      const button=event.submitter||form.querySelector('button[type="submit"]');
      const message=$('moMessage');
      const selectedProduct=productSelect.value,selectedShop=$('moShop').value,rows=variantsFor(selectedProduct);
      if(!selectedShop||!selectedProduct){message.innerHTML=note('اختر المتجر والمنتج أولاً.','error');return;}
      if(rows.length&&!variantSelect.value){message.innerHTML=note('هذا المنتج له نسخ متعددة. اختر النسخة المطابقة قبل الحفظ.','error');variantSelect.focus();return;}
      const enteredPrice=Number($('moPrice').value);
      if(!Number.isFinite(enteredPrice)||enteredPrice<=0){message.innerHTML=note('أدخل سعراً بالدولار أكبر من الصفر.','error');$('moPrice').focus();return;}
      const selectedVariant=variantSelect.value||null,selectedCondition=$('moCondition').value;
      const duplicate=offers.data.some(item=>item.shop_id===selectedShop&&item.product_id===selectedProduct&&(item.variant_id||null)===selectedVariant&&item.condition===selectedCondition);
      if(duplicate){message.innerHTML=note('هذا المنتج بهذه النسخة والحالة مضاف إلى المتجر بالفعل. يمكنك تعديل سعره أو توفره من قائمة عروض متاجري أدناه.','error');return;}
      button.disabled=true;button.textContent='جارٍ حفظ العرض…';message.innerHTML='';
      try {
        const result=await supabase.from('shop_products').insert({shop_id:selectedShop,product_id:selectedProduct,variant_id:selectedVariant,price:enteredPrice,currency:'USD',entered_price:enteredPrice,entered_currency:'USD',condition:selectedCondition,availability:$('moAvailability').value,note:$('moNote').value.trim()||null,is_active:true});
        if(result.error)throw result.error;
        renderTab('offers','تمت إضافة المنتج إلى المتجر بنجاح.');
      } catch(error) {
        message.innerHTML=note('تعذر إضافة المنتج: '+(error?.message||'خطأ غير معروف'),'error');
        button.disabled=false;button.textContent='حفظ العرض';
      }
    });

    target.querySelectorAll('.offer-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const id=form.dataset.offer;
      const current=offers.data.find(item=>item.id===id);
      const nextPrice=Number($('op'+id).value);
      const patch={availability:$('oa'+id).value,is_active:$('oi'+id).value==='true'};
      if(!current||nextPrice!==Number(current.price)){
        Object.assign(patch,{price:nextPrice,entered_price:nextPrice,entered_currency:'USD',currency:'USD'});
      }
      const result=await supabase.from('shop_products').update(patch).eq('id',id);
      if(result.error)alert(result.error.message);else alert('تم تحديث العرض.');
    }));
  }




  async function adminOrders(target) {
    const statusLabels={pending:'بانتظار رد المتجر',accepted:'مقبول',preparing:'قيد التجهيز',ready:'جاهز للاستلام',completed:'مكتمل',rejected:'مرفوض',cancelled:'ملغى'};
    const statusKeys=['pending','accepted','preparing','ready','completed','rejected','cancelled'];
    const summary=await Promise.all(statusKeys.map(status=>query(supabase.from('orders').select('id',{count:'exact',head:true}).eq('status',status))));
    target.innerHTML=shell('طلبات المنصة','متابعة جميع طلبات العملاء بين المتاجر. لا يغيّر المدير حالة الطلب إلا عند الحاجة، وتبقى إدارة الطلب اليومية لدى التاجر.',
      stats(summary.map((item,i)=>stat(item.count||0,statusLabels[statusKeys[i]])))+
      '<form id="adminOrdersFilter" class="formgrid"><div><label class="label" for="adminOrdersSearch">بحث برقم الطلب أو اسم العميل أو هاتفه</label><input class="field" id="adminOrdersSearch" type="search" placeholder="مثلاً JWS- أو اسم العميل أو الهاتف"></div><div><label class="label" for="adminOrdersStatus">حالة الطلب</label><select class="field" id="adminOrdersStatus"><option value="all">كل الحالات</option>'+statusKeys.map(s=>'<option value="'+s+'">'+statusLabels[s]+'</option>').join('')+'</select></div><div class="full dash-actions"><button class="btn" type="submit">بحث</button><span class="muted" id="adminOrdersInfo" role="status"></span></div></form>'+
      '<div id="adminOrdersResults" class="table-scroll"><div class="empty">جارٍ تحميل الطلبات…</div></div>'+
      '<div class="dash-actions"><button type="button" class="btn ghost" id="adminOrdersPrev" disabled>السابق</button><button type="button" class="btn ghost" id="adminOrdersNext" disabled>التالي</button><span class="muted" id="adminOrdersPageInfo"></span></div>');
    const form=$('adminOrdersFilter'),search=$('adminOrdersSearch'),status=$('adminOrdersStatus');
    const results=$('adminOrdersResults'),info=$('adminOrdersInfo'),prev=$('adminOrdersPrev'),next=$('adminOrdersNext'),pageInfo=$('adminOrdersPageInfo');
    let page=0,pageCount=0,loading=false;
    async function load(){
      if(loading)return;loading=true;results.innerHTML='<div class="empty">جارٍ تحميل الطلبات…</div>';
      try{
        const term=search.value.trim().replace(/[,%()]/g,' ').replace(/\s+/g,' ').trim();
        let builder=supabase.from('orders').select('id,order_code,buyer_id,seller_id,shop_id,status,customer_name,customer_phone,customer_note,merchant_note,total_usd,created_at,updated_at,status_updated_at,shops(name,city,area,address),order_items(id,product_name,variant_label,quantity,unit_price_usd,line_total_usd)',{count:'exact'}).order('created_at',{ascending:false});
        if(status.value!=='all')builder=builder.eq('status',status.value);
        if(term)builder=builder.or('order_code.ilike.%'+term+'%,customer_name.ilike.%'+term+'%,customer_phone.ilike.%'+term+'%');
        const result=await query(builder.range(page*30,page*30+29));
        const orders=result.data||[];pageCount=Math.ceil((result.count||0)/30);
        const userIds=[...new Set(orders.flatMap(o=>[o.buyer_id,o.seller_id]).filter(Boolean))];
        const profiles=userIds.length?await query(supabase.rpc('admin_get_profiles_for_users',{p_user_ids:userIds})):{data:[]};
        const profileMap=new Map((profiles.data||[]).map(p=>[p.id,p]));
        const orderIds=orders.map(o=>o.id);
        const histories=orderIds.length?await query(supabase.from('order_status_history').select('order_id,old_status,new_status,note,changed_by,created_at').in('order_id',orderIds).order('created_at',{ascending:true})):{data:[]};
        const historyMap={};(histories.data||[]).forEach(h=>(historyMap[h.order_id]||(historyMap[h.order_id]=[])).push(h));
        const adminNotes=orderIds.length?await query(supabase.from('admin_order_notes').select('order_id,note,created_by,created_at').in('order_id',orderIds).order('created_at',{ascending:false})):{data:[]};
        const notesMap={};(adminNotes.data||[]).forEach(n=>(notesMap[n.order_id]||(notesMap[n.order_id]=[])).push(n));
        results.innerHTML=orders.length?'<table class="admin-data-table"><thead><tr><th>الطلب</th><th>العميل</th><th>المتجر / التاجر</th><th>الإجمالي</th><th>الحالة</th><th>التفاصيل والإجراءات</th></tr></thead><tbody>'+
          orders.map(o=>{
            const buyer=profileMap.get(o.buyer_id)||{},seller=profileMap.get(o.seller_id)||{},shop=o.shops||{};
            const items=(o.order_items||[]).map(i=>'<li>'+esc(i.product_name)+(i.variant_label?' · '+esc(i.variant_label):'')+' — '+Number(i.quantity)+' × '+money(i.unit_price_usd)+' = '+money(i.line_total_usd)+'</li>').join('');
            const history=(historyMap[o.id]||[]).map(h=>'<div class="order-history-event"><span class="order-history-dot"></span><div><strong>'+esc(statusLabels[h.new_status]||h.new_status)+'</strong><time>'+dateText(h.created_at)+'</time>'+(h.note?'<p>'+esc(h.note)+'</p>':'')+'</div></div>').join('');
            const terminal=['completed','rejected','cancelled'].includes(o.status),internalNotes=(notesMap[o.id]||[]).map(n=>'<div class="muted">'+esc(n.note)+' <time>'+dateText(n.created_at)+'</time></div>').join(''),latestInternalNote=(notesMap[o.id]||[])[0]?.note||'';
            return '<tr data-page-row data-search="'+esc([o.order_code,o.customer_name,o.customer_phone,shop.name,shop.city,shop.area,buyer.display_name,seller.display_name].join(' ').toLocaleLowerCase())+'"><td><strong>'+esc(o.order_code)+'</strong><div class="muted">'+dateText(o.created_at)+'</div></td><td>'+esc(o.customer_name)+'<div class="muted">'+esc(o.customer_phone)+'</div><div class="muted">'+esc(buyer.display_name||'')+'</div></td><td><strong>'+esc(shop.name||'متجر')+'</strong><div class="muted">'+esc([shop.city,shop.area,shop.address].filter(Boolean).join(' · '))+'</div><div class="muted">التاجر: '+esc(seller.display_name||'—')+'</div></td><td>'+money(o.total_usd)+'</td><td><span class="tag">'+esc(statusLabels[o.status]||o.status)+'</span></td><td><details><summary>عرض التفاصيل والإجراءات</summary><div class="admin-order-details"><strong>المنتجات</strong><ul>'+items+'</ul>'+(o.customer_note?'<p>ملاحظة العميل: '+esc(o.customer_note)+'</p>':'')+(o.merchant_note?'<p>رد التاجر: '+esc(o.merchant_note)+'</p>':'')+'<strong>تاريخ الحالة</strong><div class="order-history">'+(history||'<div class="muted">لا يوجد سجل حالات.</div>')+'</div>'+'<div class="admin-order-internal-notes"><strong>ملاحظات الإدارة الداخلية</strong>'+(internalNotes||'<div class="muted">لا توجد ملاحظات داخلية بعد.</div>')+'</div>'+'<form class="admin-order-note" data-order-id="'+o.id+'"><label class="label">ملاحظة داخلية للإدارة</label><textarea class="field" name="note" rows="2" maxlength="1000" required placeholder="سبب المتابعة أو الإجراء الإداري">'+esc(latestInternalNote)+'</textarea><div class="dash-actions"><button class="btn ghost" type="submit">حفظ الملاحظة</button>'+(terminal?'':'<button class="btn danger" type="button" data-admin-cancel-order="'+o.id+'">إلغاء الطلب إدارياً</button>')+'<span class="muted" role="status"></span></div></form></div></details></td></tr>';
          }).join('')+'</tbody></table>':'<div class="empty">لا توجد طلبات مطابقة لخيارات البحث.</div>';
        info.textContent='إجمالي النتائج: '+(result.count||0);
        prev.disabled=page<=0;next.disabled=page+1>=pageCount;
        pageInfo.textContent=pageCount?'صفحة '+(page+1)+' من '+pageCount:'لا توجد صفحات';
        results.querySelectorAll('.admin-order-note').forEach(form=>form.addEventListener('submit',async e=>{
          e.preventDefault();const button=form.querySelector('button[type="submit"]'),message=form.querySelector('[role="status"]'),noteValue=form.elements.note.value.trim();
          if(noteValue.length<3){message.textContent='اكتب ملاحظة لا تقل عن 3 أحرف.';return;}
          button.disabled=true;
          const saved=await supabase.rpc('admin_update_shop_order',{p_order_id:form.dataset.orderId,p_action:'note',p_admin_note:noteValue});
          if(saved.error){message.textContent=saved.error.message;button.disabled=false;return;}
          await load();info.textContent='تم حفظ الملاحظة الداخلية.';
        }));
        results.querySelectorAll('[data-admin-cancel-order]').forEach(button=>button.addEventListener('click',async()=>{
          const form=button.closest('form'),noteValue=form?.elements.note.value.trim();
          if(!noteValue||noteValue.length<3){alert('اكتب سبباً واضحاً قبل إلغاء الطلب.');form?.elements.note.focus();return;}
          if(!confirm('سيتم إلغاء الطلب وتسجيل الإجراء في سجل الإدارة. هل تريد المتابعة؟'))return;
          button.disabled=true;
          const changed=await supabase.rpc('admin_update_shop_order',{p_order_id:button.dataset.adminCancelOrder,p_action:'cancel',p_admin_note:noteValue});
          if(changed.error){alert(changed.error.message);button.disabled=false;return;}
          await load();
        }));
      }catch(error){results.innerHTML=note(error.message||'تعذر تحميل الطلبات.','error');}
      finally{loading=false;}
    }
    form.addEventListener('submit',e=>{e.preventDefault();page=0;load();});
    status.addEventListener('change',()=>{page=0;load();});
    prev.addEventListener('click',()=>{page=Math.max(0,page-1);load();});
    next.addEventListener('click',()=>{if(page+1<pageCount){page++;load();}});
    await load();
  }

  async function adminReviews(target) {
    const [reviewsResult,reportsResult]=await Promise.all([
      query(supabase.rpc('admin_list_reviews')),
      query(supabase.from('product_shop_review_reports').select('id,review_id,reporter_id,reason,details,status,admin_note,created_at,reviewed_at').order('created_at',{ascending:false}).limit(500))
    ]);
    const reviews=reviewsResult.data||[],reports=reportsResult.data||[];
    const reviewMap=new Map(reviews.map(review=>[review.id,review]));
    const ids=[...new Set([...reviews.map(r=>r.reviewer_id),...reports.map(r=>r.reporter_id)].filter(Boolean))];
    const profiles=ids.length?await query(supabase.rpc('admin_get_profiles_for_users',{p_user_ids:ids})):{data:[]};
    const profileMap=new Map((profiles.data||[]).map(p=>[p.id,p]));
    const reasonLabels={spam:'رسائل مزعجة أو تكرار',abuse:'إساءة أو ألفاظ غير مناسبة',false_information:'معلومات مضللة',conflict_of_interest:'تضارب مصالح أو تقييم غير موثوق',other:'سبب آخر'};
    target.innerHTML=shell('إدارة التقييمات والبلاغات','التقييمات مرتبطة بمشتريات مكتملة. إخفاء التقييم يمنع ظهوره للعامة مع الاحتفاظ به لصاحبه والإدارة.',
      stats([stat(reviews.length,'إجمالي التقييمات'),stat(reviews.filter(r=>r.moderation_status==='published').length,'منشور'),stat(reviews.filter(r=>r.moderation_status==='hidden').length,'مخفي'),stat(reports.filter(r=>r.status==='pending').length,'بلاغات تنتظر المراجعة')])+
      shell('التقييمات','يمكن إخفاء التقييم المخالف أو إعادة نشره.',tableToolsMarkup('adminReviewsTools','ابحث في التقييمات...')+
        '<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>التقييم</th><th>صاحب التقييم</th><th>المتجر / المنتج</th><th>التاريخ</th><th>الحالة</th><th>الإجراء</th></tr></thead><tbody>'+
        reviews.map(r=>{const user=profileMap.get(r.reviewer_id)||{};return '<tr data-page-row data-search="'+esc([r.comment,r.shop_name,r.product_name,user.display_name].join(' ').toLocaleLowerCase())+'"><td><strong>'+('★'.repeat(Number(r.rating)))+' ('+r.rating+'/5)</strong><div>'+esc(r.comment||'بدون تعليق')+'</div><div class="muted">طلب: '+esc(r.order_id)+'</div></td><td>'+esc(user.display_name||'مستخدم')+'<div class="muted">'+esc(user.phone||'')+'</div></td><td>'+esc(r.shop_name||'—')+'<div class="muted">'+esc(r.product_name||'تقييم متجر')+'</div></td><td>'+dateText(r.created_at)+'</td><td><span class="tag">'+(r.moderation_status==='hidden'?'مخفي':'منشور')+'</span>'+(r.moderation_note?'<div class="muted">'+esc(r.moderation_note)+'</div>':'')+'</td><td><button type="button" class="btn '+(r.moderation_status==='hidden'?'':'danger')+'" data-review-id="'+r.id+'" data-review-next="'+(r.moderation_status==='hidden'?'published':'hidden')+'">'+(r.moderation_status==='hidden'?'إعادة النشر':'إخفاء')+'</button></td></tr>';}).join('')+
        '</tbody></table></div>')+
      shell('بلاغات التقييمات','راجع البلاغ واتخذ قراراً موثقاً. معالجة البلاغ لا تخفي التقييم تلقائياً؛ يمكن تنفيذ الإخفاء من قسم التقييمات.',tableToolsMarkup('adminReportsTools','ابحث في البلاغات...')+
        '<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>البلاغ</th><th>التقييم المُبلّغ عنه</th><th>صاحب البلاغ</th><th>التاريخ</th><th>الحالة</th><th>الإجراء</th></tr></thead><tbody>'+
        reports.map(r=>{const user=profileMap.get(r.reporter_id)||{};const review=reviewMap.get(r.review_id)||{};return '<tr data-page-row data-search="'+esc([reasonLabels[r.reason],r.details,review.comment,user.display_name].join(' ').toLocaleLowerCase())+'"><td><strong>'+esc(reasonLabels[r.reason]||r.reason)+'</strong><div>'+esc(r.details||'لا توجد تفاصيل إضافية')+'</div></td><td>'+esc(review.comment||'التقييم غير متاح')+'<div class="muted">'+Number(review.rating||0)+'/5 · '+(review.moderation_status==='hidden'?'مخفي':'منشور')+'</div></td><td>'+esc(user.display_name||'مستخدم')+'</td><td>'+dateText(r.created_at)+'</td><td><span class="tag">'+({pending:'بانتظار المراجعة',resolved:'تمت المعالجة',dismissed:'مرفوض'}[r.status]||r.status)+'</span>'+(r.admin_note?'<div class="muted">'+esc(r.admin_note)+'</div>':'')+'</td><td>'+(r.status==='pending'?'<form class="admin-review-report-action" data-report-id="'+r.id+'"><textarea class="field" name="note" rows="2" maxlength="1000" placeholder="ملاحظة الإدارة (اختياري)"></textarea><div class="dash-actions"><button class="btn" type="submit" data-report-action="resolved">معالجة</button><button class="btn ghost" type="submit" data-report-action="dismissed">رفض البلاغ</button><span class="muted" role="status"></span></div></form>':'—')+'</td></tr>';}).join('')+
        '</tbody></table></div>'));
    bindTableTools(target,'adminReviewsTools');bindTableTools(target,'adminReportsTools');
    target.querySelectorAll('[data-review-id]').forEach(button=>button.addEventListener('click',async()=>{
      const next=button.dataset.reviewNext,noteValue=prompt(next==='hidden'?'سبب إخفاء التقييم (اختياري):':'ملاحظة إعادة النشر (اختياري):');
      if(noteValue===null)return;
      button.disabled=true;
      const result=await supabase.rpc('admin_set_review_moderation',{p_review_id:button.dataset.reviewId,p_status:next,p_note:noteValue.trim()||null});
      if(result.error){alert(result.error.message);button.disabled=false;return;}
      await renderTab('reviews',next==='hidden'?'تم إخفاء التقييم.':'تمت إعادة نشر التقييم.');
    }));
    target.querySelectorAll('.admin-review-report-action').forEach(form=>form.addEventListener('submit',async e=>{
      e.preventDefault();const button=e.submitter,action=button?.dataset.reportAction;if(!action)return;
      const message=form.querySelector('[role="status"]');button.disabled=true;
      const result=await supabase.rpc('admin_review_review_report',{p_report_id:form.dataset.reportId,p_action:action,p_admin_note:form.elements.note.value.trim()||null});
      if(result.error){message.textContent=result.error.message;button.disabled=false;return;}
      await renderTab('reviews',action==='resolved'?'تمت معالجة البلاغ.':'تم رفض البلاغ.');
    }));
  }

  async function adminNotifications(target) {
    const adminId=session().user.id;
    const [notificationsResult,readsResult]=await Promise.all([
      query(supabase.from('admin_notifications').select('id,category,severity,title,body,target_tab,entity_type,entity_id,created_at').order('created_at',{ascending:false}).limit(300)),
      query(supabase.from('admin_notification_reads').select('notification_id,read_at').eq('admin_id',adminId))
    ]);
    const notifications=notificationsResult.data||[];
    const readMap=new Map((readsResult.data||[]).map(row=>[row.notification_id,row.read_at]));
    const categoryLabels={general:'عام',merchant:'التجار',user:'المستخدمون'};
    const severityLabels={info:'معلومة',success:'نجاح',warning:'يتطلب الانتباه',urgent:'عاجل'};
    const counts={general:0,merchant:0,user:0};
    notifications.forEach(item=>{if(!readMap.has(item.id))counts[item.category]=(counts[item.category]||0)+1;});
    target.innerHTML=shell('مركز الإشعارات الإدارية','إشعارات تشغيلية مشتركة بين المديرين، مع حالة قراءة مستقلة لكل مدير.',
      stats([stat(counts.general,'إشعارات عامة غير مقروءة'),stat(counts.merchant,'إشعارات التجار غير مقروءة'),stat(counts.user,'إشعارات المستخدمين غير مقروءة')])+
      '<div class="formgrid" style="margin:14px 0">'+
      '<div><label class="label" for="adminNotificationCategory">تصنيف الإشعارات</label><select class="field" id="adminNotificationCategory"><option value="all">جميع الإشعارات</option><option value="general">عام</option><option value="merchant">التجار</option><option value="user">المستخدمون</option></select></div>'+
      '<div><label class="label" for="adminNotificationState">حالة القراءة</label><select class="field" id="adminNotificationState"><option value="all">الكل</option><option value="unread">غير مقروءة</option><option value="read">مقروءة</option></select></div>'+
      '<div class="full"><button type="button" class="btn ghost" id="adminNotificationsMarkAll">تحديد الكل كمقروء</button></div></div>'+
      '<div id="adminNotificationsList"></div>')+
      shell('إضافة إشعار عام','يرسل تنبيهاً داخلياً يظهر لجميع المديرين، ولا يرسل رسالة إلى التجار أو المستخدمين.',
        '<form id="adminGeneralNotificationForm" class="formgrid">'+
        field('عنوان الإشعار','adminGeneralTitle','text','','maxlength="160" required')+
        '<div class="full"><label class="label" for="adminGeneralBody">نص الإشعار</label><textarea class="field" id="adminGeneralBody" rows="3" maxlength="1000" required></textarea></div>'+
        '<div class="full"><button class="btn" type="submit">نشر الإشعار العام</button><span id="adminGeneralMessage" role="status" aria-live="polite"></span></div></form>')+
      shell('إرسال إشعار للتجار أو المستخدمين','يُنشئ إشعاراً داخل حساب كل مستلم، مع عداد غير المقروء في الشريط العلوي.',
        '<form id="adminUserNotificationForm" class="formgrid">'+
        '<div><label class="label" for="adminUserNotificationAudience">الفئة المستهدفة</label><select class="field" id="adminUserNotificationAudience" required><option value="merchant">التجار</option><option value="customer">المستخدمون العاديون</option></select></div>'+
        field('عنوان الإشعار','adminUserNotificationTitle','text','','maxlength="160" required')+
        '<div class="full"><label class="label" for="adminUserNotificationBody">نص الإشعار</label><textarea class="field" id="adminUserNotificationBody" rows="3" maxlength="1000" required></textarea></div>'+
        field('رابط داخلي اختياري','adminUserNotificationPath','text','','maxlength="500" placeholder="/dashboard"')+
        '<div class="full"><button class="btn" type="submit">إرسال الإشعار</button><span id="adminUserNotificationMessage" role="status" aria-live="polite"></span></div></form>');
    const broadcastPanel=$('adminUserNotificationForm')?.closest('.panel');
    if(broadcastPanel)target.insertBefore(broadcastPanel,target.firstElementChild);
    const list=$('adminNotificationsList');
    const renderList=()=>{
      const category=$('adminNotificationCategory').value;
      const state=$('adminNotificationState').value;
      const filtered=notifications.filter(item=>
        (category==='all'||item.category===category) &&
        (state==='all'||(state==='unread'?!readMap.has(item.id):readMap.has(item.id)))
      );
      list.innerHTML=filtered.length?'<div class="notification-stack">'+filtered.map(item=>{
        const isRead=readMap.has(item.id);
        return '<article class="panel notification-item" style="border-inline-start:4px solid '+(isRead?'#d7ded9':item.severity==='urgent'?'#c43b3b':item.severity==='warning'?'#d28a24':'#268453')+';margin:10px 0">'+
          '<div class="dash-heading"><div><span class="tag">'+categoryLabels[item.category]+'</span> <span class="tag">'+severityLabels[item.severity]+'</span> '+(isRead?'<span class="muted">مقروء</span>':'<strong class="muted">جديد</strong>')+
          '<h3 style="margin:8px 0 4px">'+esc(item.title)+'</h3><div>'+esc(item.body)+'</div><div class="muted">'+dateText(item.created_at)+'</div></div></div>'+
          '<div class="dash-actions">'+(item.target_tab?'<button type="button" class="btn" data-notification-open="'+item.id+'" data-notification-tab="'+esc(item.target_tab)+'">فتح القسم المرتبط</button>':'')+
          (!isRead?'<button type="button" class="btn ghost" data-notification-read="'+item.id+'">تحديد كمقروء</button>':'')+'</div></article>';
      }).join('')+'</div>':'<div class="empty">لا توجد إشعارات تطابق عوامل التصفية.</div>';
      list.querySelectorAll('[data-notification-read]').forEach(button=>button.addEventListener('click',async()=>{
        button.disabled=true;
        const id=button.dataset.notificationRead;
        const result=await supabase.from('admin_notification_reads').upsert({notification_id:id,admin_id:adminId,read_at:new Date().toISOString()},{onConflict:'notification_id,admin_id'});
        if(result.error){alert(result.error.message);button.disabled=false;return;}
        readMap.set(id,new Date().toISOString());if(onNotificationChange)onNotificationChange();renderList();
      }));
      list.querySelectorAll('[data-notification-open]').forEach(button=>button.addEventListener('click',async()=>{
        const id=button.dataset.notificationOpen,requestedTab=button.dataset.notificationTab,tab=requestedTab==='payments'&&!primaryAdmin?'shops':requestedTab;
        if(!readMap.has(id)){
          const result=await supabase.from('admin_notification_reads').upsert({notification_id:id,admin_id:adminId,read_at:new Date().toISOString()},{onConflict:'notification_id,admin_id'});
          if(result.error){alert(result.error.message);return;}
          readMap.set(id,new Date().toISOString());
        }
        if(onNotificationChange)onNotificationChange();
        selectTab(tab);
      }));
    };
    $('adminNotificationCategory').addEventListener('change',renderList);
    $('adminNotificationState').addEventListener('change',renderList);
    $('adminNotificationsMarkAll').addEventListener('click',async()=>{
      const unread=notifications.filter(item=>!readMap.has(item.id));
      if(!unread.length)return;
      const now=new Date().toISOString();
      const result=await supabase.from('admin_notification_reads').upsert(unread.map(item=>({notification_id:item.id,admin_id:adminId,read_at:now})),{onConflict:'notification_id,admin_id'});
      if(result.error){alert(result.error.message);return;}
      unread.forEach(item=>readMap.set(item.id,now));if(onNotificationChange)onNotificationChange();renderList();
    });
    $('adminGeneralNotificationForm').addEventListener('submit',async event=>{
      event.preventDefault();
      const button=event.currentTarget.querySelector('button[type="submit"]');
      const message=$('adminGeneralMessage');button.disabled=true;message.textContent='جارٍ النشر…';
      const result=await supabase.from('admin_notifications').insert({
        category:'general',severity:'info',title:$('adminGeneralTitle').value.trim(),
        body:$('adminGeneralBody').value.trim(),dedupe_key:'general:'+crypto.randomUUID(),created_by:adminId
      });
      if(result.error){message.textContent=result.error.message;button.disabled=false;return;}
      renderTab('notifications','تم نشر الإشعار العام لجميع المديرين.');
    });
    $('adminUserNotificationForm').addEventListener('submit',async event=>{
      event.preventDefault();
      const form=event.currentTarget,button=form.querySelector('button[type="submit"]'),message=$('adminUserNotificationMessage');
      const audience=$('adminUserNotificationAudience').value,title=$('adminUserNotificationTitle').value.trim(),body=$('adminUserNotificationBody').value.trim(),targetPath=$('adminUserNotificationPath').value.trim()||null;
      button.disabled=true;message.textContent='جارٍ إرسال الإشعار…';
      const result=await supabase.rpc('admin_send_user_notification',{p_audience:audience,p_title:title,p_body:body,p_target_path:targetPath});
      if(result.error){message.textContent=result.error.message;button.disabled=false;return;}
      const count=Number(result.data||0),label=audience==='merchant'?'تاجراً':'مستخدماً';
      if(onNotificationChange)onNotificationChange();
      renderTab('notifications',count?'تم إرسال الإشعار إلى '+count+' '+label+'.':'لم يُرسل الإشعار؛ لا توجد حسابات ضمن الفئة المحددة.');
    });
    renderList();
  }

  async function userNotifications(target) {
    const userId=session().user.id;
    const result=await query(supabase.from('user_notifications').select('id,audience,title,body,target_path,created_at,read_at').eq('recipient_id',userId).order('created_at',{ascending:false}).limit(200));
    const notifications=result.data||[];
    const unreadCount=notifications.filter(item=>!item.read_at).length;
    target.innerHTML=shell('صندوق الإشعارات','الإشعارات المرسلة إلى حسابك فقط، ولا يمكن للحسابات الأخرى الاطلاع عليها.',
      stats([stat(notifications.length,'إجمالي الإشعارات'),stat(unreadCount,'غير مقروءة')])+
      '<div class="dash-actions"><button type="button" class="btn ghost" id="userNotificationsMarkAll" '+(unreadCount?'':'disabled')+'>تحديد الكل كمقروء</button></div>'+
      '<div id="userNotificationsList"></div>');
    const list=$('userNotificationsList');
    const renderList=()=>{
      list.innerHTML=notifications.length?'<div class="notification-stack">'+notifications.map(item=>
        '<article class="panel notification-item" style="border-inline-start:4px solid '+(item.read_at?'#d7ded9':'#268453')+';margin:10px 0">'+
        '<div class="dash-heading"><div><span class="tag">'+(item.audience==='merchant'?'للتجار':'للمستخدمين')+'</span> '+(item.read_at?'<span class="muted">مقروء</span>':'<strong class="muted">جديد</strong>')+
        '<h3 style="margin:8px 0 4px">'+esc(item.title)+'</h3><div>'+esc(item.body)+'</div><div class="muted">'+dateText(item.created_at)+'</div></div></div>'+
        '<div class="dash-actions">'+(item.target_path?'<button type="button" class="btn" data-user-notification-open="'+item.id+'">فتح الرابط</button>':'')+
        (!item.read_at?'<button type="button" class="btn ghost" data-user-notification-read="'+item.id+'">تحديد كمقروء</button>':'')+'</div></article>'
      ).join('')+'</div>':'<div class="empty">لا توجد إشعارات في حسابك حالياً.</div>';
      list.querySelectorAll('[data-user-notification-read],[data-user-notification-open]').forEach(button=>button.addEventListener('click',async()=>{
        const item=notifications.find(row=>row.id===(button.dataset.userNotificationRead||button.dataset.userNotificationOpen));
        if(!item)return;
        if(!item.read_at){
          button.disabled=true;
          const now=new Date().toISOString();
          const saved=await supabase.from('user_notifications').update({read_at:now}).eq('id',item.id).eq('recipient_id',userId).is('read_at',null);
          if(saved.error){alert(saved.error.message);button.disabled=false;return;}
          item.read_at=now;
          if(onNotificationChange)onNotificationChange();
        }
        const shouldOpen=Boolean(button.dataset.userNotificationOpen),targetPath=item.target_path;
        if(shouldOpen&&targetPath&&navigate){navigate(targetPath);return;}
        await renderTab('notifications');
      }));
    };
    $('userNotificationsMarkAll').addEventListener('click',async()=>{
      if(!notifications.some(item=>!item.read_at))return;
      const now=new Date().toISOString();
      const saved=await supabase.from('user_notifications').update({read_at:now}).eq('recipient_id',userId).is('read_at',null);
      if(saved.error){alert(saved.error.message);return;}
      notifications.forEach(item=>{if(!item.read_at)item.read_at=now;});
      if(onNotificationChange)onNotificationChange();
      await renderTab('notifications');
    });
    renderList();
  }

  async function adminAudit(target) {
    if(!primaryAdmin){target.innerHTML=note('ليس لديك صلاحية الاطلاع على سجل العمليات الإدارية.','error');return;}
    const result=await query(supabase.from('admin_audit_logs').select('id,actor_id,action,entity_table,entity_id,old_data,new_data,created_at').order('created_at',{ascending:false}).limit(500));
    const rows=result.data||[],ids=[...new Set(rows.map(r=>r.actor_id).filter(Boolean))];
    const profiles=ids.length?await query(supabase.rpc('admin_get_profiles_for_users',{p_user_ids:ids})):{data:[]};
    const names=new Map((profiles.data||[]).map(p=>[p.id,p.display_name]));
    target.innerHTML=shell('سجل العمليات الإدارية','سجل تلقائي للتغييرات التي ينفذها المديرون على البيانات المهمة. لا تُسجل كلمات المرور أو مفاتيح الوصول أو بيانات الاتصال الشخصية داخل تفاصيل السجل.',
      '<p class="muted">يعرض أحدث 500 عملية. لا يمكن تعديل السجل أو حذفه من لوحة الإدارة.</p>'+
      tableToolsMarkup('adminAuditTools','ابحث باسم الجدول أو نوع العملية أو معرّف السجل...')+
      (rows.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>التاريخ</th><th>المدير</th><th>العملية</th><th>السجل المتأثر</th><th>التغييرات</th></tr></thead><tbody>'+
      rows.map(r=>'<tr data-page-row data-search="'+esc([r.entity_table,r.entity_id,r.action,names.get(r.actor_id)||''].join(' ').toLocaleLowerCase())+'"><td>'+dateText(r.created_at)+'</td><td>'+esc(names.get(r.actor_id)||'مدير')+'<div class="muted">'+esc(r.actor_id||'')+'</div></td><td><span class="tag">'+esc(r.action)+'</span></td><td>'+esc(r.entity_table)+'<div class="muted">'+esc(r.entity_id||'—')+'</div></td><td><details><summary>عرض التفاصيل</summary><pre class="admin-audit-json">'+esc(JSON.stringify({before:r.old_data,after:r.new_data},null,2))+'</pre></details></td></tr>').join('')+
      '</tbody></table></div>':'<div class="empty">لا توجد عمليات إدارية مسجلة بعد.</div>'));
    bindTableTools(target,'adminAuditTools');
  }

  async function adminUsers(target) {
    target.innerHTML = '<div class="empty">جارٍ تحميل حسابات المستخدمين…</div>';
    const loaded = await supabase.functions.invoke('admin-user-management', { body: { action: 'list' } });
    if (loaded.error) throw loaded.error;
    if (loaded.data?.error) throw new Error(loaded.data.error);
    const users = loaded.data?.users || [];
    const typeLabel = value => value === 'merchant' ? 'تاجر' : 'مستخدم';
    const shopStatus = value => ({active:'نشط',suspended:'موقوف',pending:'قيد المراجعة',rejected:'مرفوض'}[value] || value || '—');
    target.innerHTML = shell('إدارة المستخدمين','عرض الحسابات وملفاتها ومتاجرها، مع إمكانية تعطيل الحساب أو إعادة تفعيله. لا يمكن تعطيل حسابات المديرين من هنا.',
      stats([
        stat(users.length,'إجمالي الحسابات'),
        stat(users.filter(user=>user.account_type==='customer').length,'المستخدمون'),
        stat(users.filter(user=>user.account_type==='merchant').length,'التجار'),
        stat(users.filter(user=>user.is_disabled).length,'حسابات معطلة')
      ])+
      '<div class="table-tools" style="margin-top:16px;display:flex;gap:10px;flex-wrap:wrap;align-items:center">'+
      '<input class="field" id="adminUsersSearch" type="search" placeholder="ابحث بالاسم أو البريد أو الهاتف أو المتجر" style="flex:1;min-width:220px">'+
      '<select class="field" id="adminUsersType" aria-label="فلترة نوع الحساب"><option value="all">كل أنواع الحسابات</option><option value="customer">مستخدم</option><option value="merchant">تاجر</option></select>'+
      '<select class="field" id="adminUsersStatus" aria-label="فلترة حالة الحساب"><option value="all">كل الحالات</option><option value="active">مفعّل</option><option value="disabled">معطّل</option></select>'+
      '<span class="muted" id="adminUsersCount"></span></div>'+
      '<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>الحساب</th><th>النوع</th><th>المتاجر</th><th>الحالة</th><th>تاريخ التسجيل</th><th>الملف والإجراء</th></tr></thead><tbody id="adminUsersRows"></tbody></table></div>'+
      '<div class="muted" style="margin-top:12px">تعطيل الحساب يمنع تسجيل الدخول وتجديد الجلسات. قد تبقى رموز الدخول الحالية صالحة حتى انتهاء مدتها القصيرة.</div>');
    const search=$('adminUsersSearch'),type=$('adminUsersType'),status=$('adminUsersStatus'),rows=$('adminUsersRows'),count=$('adminUsersCount');
    const detailsHtml=user=>{
      const shops=user.shops||[];
      return '<div class="panel" style="margin:8px 0;background:var(--surface-soft,#f7f9f7)">'+
        '<div class="statrow">'+
        '<div><strong>البريد الإلكتروني</strong><div>'+esc(user.email||'—')+'</div></div>'+
        '<div><strong>رقم الهاتف</strong><div>'+esc(user.phone||'—')+'</div></div>'+
        '<div><strong>الموقع المحفوظ</strong><div>'+esc(user.preferred_location_label||'—')+'</div></div>'+
        '<div><strong>تأكيد البريد</strong><div>'+(user.email_confirmed?'مؤكد':'غير مؤكد')+'</div></div>'+
        '<div><strong>تأكيد الهاتف</strong><div>'+(user.phone_confirmed?'مؤكد':'غير مؤكد')+'</div></div>'+
        '<div><strong>آخر تسجيل دخول</strong><div>'+esc(dateText(user.last_sign_in_at))+'</div></div>'+
        '<div><strong>معرّف الحساب</strong><div style="word-break:break-all">'+esc(user.id)+'</div></div>'+
        '</div>'+
        '<h4 style="margin:14px 0 8px">المتاجر المرتبطة ('+shops.length+')</h4>'+
        (shops.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المتجر</th><th>الموقع</th><th>العنوان</th><th>الحالة</th><th>التوثيق</th></tr></thead><tbody>'+
          shops.map(shop=>'<tr><td>'+esc(shop.name)+'</td><td>'+esc([shop.city,shop.area].filter(Boolean).join(' · ')||'—')+'</td><td>'+esc(shop.address||'—')+'</td><td>'+esc(shopStatus(shop.status))+'</td><td>'+(shop.is_verified?'موثق':'غير موثق')+(shop.is_demo?' · تجريبي':'')+'</td></tr>').join('')+
        '</tbody></table></div>':'<div class="muted">لا توجد متاجر مرتبطة بهذا الحساب.</div>')+
        '</div>';
    };
    const render=()=>{
      const term=search.value.trim().toLocaleLowerCase();
      const filtered=users.filter(user=>{
        const matchesType=type.value==='all'||user.account_type===type.value;
        const matchesStatus=status.value==='all'||(status.value==='disabled'?user.is_disabled:!user.is_disabled);
        const searchable=[user.display_name,user.email,user.phone,...(user.shops||[]).map(shop=>shop.name)].join(' ').toLocaleLowerCase();
        return matchesType&&matchesStatus&&(!term||searchable.includes(term));
      });
      count.textContent='عرض '+filtered.length+' من '+users.length;
      rows.innerHTML=filtered.length?filtered.map(user=>{
        const protectedAdmin=!!user.admin_role;
        const state=user.is_disabled?'<span class="notice error" style="display:inline-block;margin:0;padding:3px 8px">معطّل</span>':'<span class="notice ok" style="display:inline-block;margin:0;padding:3px 8px">مفعّل</span>';
        const action=protectedAdmin?'<span class="muted">حساب مدير محمي</span>':
          '<button type="button" class="btn '+(user.is_disabled?'':'danger')+'" data-toggle-user="'+esc(user.id)+'">'+(user.is_disabled?'تفعيل الحساب':'تعطيل الحساب')+'</button>';
        return '<tr><td><strong>'+esc(user.display_name||'بدون اسم')+'</strong><div class="muted">'+esc(user.email||user.phone||'—')+'</div></td>'+
          '<td>'+typeLabel(user.account_type)+'</td><td>'+((user.shops||[]).length)+'</td><td>'+state+'</td>'+
          '<td>'+esc(dateText(user.created_at))+'</td><td><button type="button" class="btn ghost" data-view-user="'+esc(user.id)+'">عرض الملف</button> '+action+'</td></tr>'+
          '<tr id="adminUserDetails-'+esc(user.id)+'" hidden><td colspan="6">'+detailsHtml(user)+'</td></tr>';
      }).join(''):'<tr><td colspan="6" class="muted">لا توجد حسابات مطابقة للفلترة.</td></tr>';
      rows.querySelectorAll('[data-view-user]').forEach(button=>button.addEventListener('click',()=>{
        const detail=$('adminUserDetails-'+button.dataset.viewUser);
        const open=detail.hidden;detail.hidden=!open;button.textContent=open?'إخفاء الملف':'عرض الملف';
      }));
      rows.querySelectorAll('[data-toggle-user]').forEach(button=>button.addEventListener('click',async()=>{
        const user=users.find(item=>item.id===button.dataset.toggleUser);
        if(!user)return;
        const disabling=!user.is_disabled;
        const prompt=disabling?'سيتم منع هذا الحساب من تسجيل الدخول وتجديد الجلسات. هل تريد المتابعة؟':'سيُسمح لهذا الحساب بتسجيل الدخول مجدداً. هل تريد المتابعة؟';
        if(!confirm(prompt))return;
        button.disabled=true;
        const result=await supabase.functions.invoke('admin-user-management',{body:{action:disabling?'disable':'enable',userId:user.id}});
        if(result.error||result.data?.error){
          alert(result.data?.error||result.error?.message||'تعذر تغيير حالة الحساب.');
          button.disabled=false;return;
        }
        const refreshed=await supabase.functions.invoke('admin-user-management',{body:{action:'list'}});
        if(refreshed.error||refreshed.data?.error){alert('تم تغيير الحالة، لكن تعذر تحديث القائمة. أعد تحميل التبويب.');return;}
        users.splice(0,users.length,...(refreshed.data.users||[]));
        render();
      }));
    };
    [search,type,status].forEach(control=>control.addEventListener(control===search?'input':'change',render));
    render();
  }

  async function adminManagers(target) {
    const [adminsResult] = await Promise.all([
      query(supabase.rpc('admin_list_admins'))
    ]);
    const managers = adminsResult.data || [];
    target.innerHTML = shell('إضافة مدير ثانٍ','ابحث عن مستخدم مسجل ببريده الإلكتروني، ثم عيّنه مديراً. لا يمكن للمدير الثاني إدارة المديرين.',
      '<form id="adminUserSearch" class="formgrid">'+
      field('البريد الإلكتروني للمستخدم','adminUserEmail','email','','autocomplete="off" required')+
      '<div class="full"><button class="btn" type="submit">بحث عن مستخدم</button><span id="adminUserSearchMessage" role="status" aria-live="polite"></span></div></form>'+
      '<div id="adminUserSearchResults"></div>')+
      shell('المديرون الحاليون','المدير الرئيسي لا يمكن إزالته. يمكنك إزالة المدير الثاني عند الحاجة.',
      '<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>الاسم</th><th>البريد الإلكتروني</th><th>الصلاحية</th><th>الإجراء</th></tr></thead><tbody>'+
      managers.map(item=>'<tr><td>'+esc(item.display_name||'—')+'</td><td>'+esc(item.email)+'</td><td>'+(item.role==='owner'?'المدير الرئيسي':'مدير ثانٍ')+'</td><td>'+(item.role==='owner'?'<span class="muted">محمي</span>':'<button type="button" class="btn danger" data-remove-admin="'+esc(item.user_id)+'">إزالة المدير</button>')+'</td></tr>').join('')+
      '</tbody></table></div>');
    const searchForm=$('adminUserSearch');
    searchForm.addEventListener('submit',async event=>{
      event.preventDefault();
      const email=$('adminUserEmail').value.trim();
      const message=$('adminUserSearchMessage'),results=$('adminUserSearchResults');
      message.textContent='جارٍ البحث…';results.innerHTML='';
      const result=await supabase.rpc('admin_search_users',{p_email:email});
      if(result.error){message.innerHTML=note(result.error.message,'error');return;}
      const users=result.data||[];
      message.textContent=users.length?'اختر الحساب الصحيح من النتائج:':'لم يتم العثور على مستخدم غير معيّن كمدير بهذا البريد.';
      results.innerHTML=users.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>الاسم</th><th>البريد الإلكتروني</th><th>نوع الحساب</th><th></th></tr></thead><tbody>'+
        users.map(user=>'<tr><td>'+esc(user.display_name||'—')+'</td><td>'+esc(user.email)+'</td><td>'+esc(user.account_type||'customer')+'</td><td><button type="button" class="btn" data-promote-admin="'+esc(user.user_id)+'">تعيينه مديراً</button></td></tr>').join('')+
        '</tbody></table></div>':'';
      results.querySelectorAll('[data-promote-admin]').forEach(button=>button.addEventListener('click',async()=>{
        if(!confirm('هل تريد منح هذا المستخدم صلاحيات المدير؟'))return;
        button.disabled=true;
        const added=await supabase.rpc('admin_add_admin_by_email',{p_email:users.find(u=>u.user_id===button.dataset.promoteAdmin)?.email});
        if(added.error){message.innerHTML=note(added.error.message,'error');button.disabled=false;return;}
        renderTab('admins','تمت إضافة المدير الثاني بنجاح.');
      }));
    });
    target.querySelectorAll('[data-remove-admin]').forEach(button=>button.addEventListener('click',async()=>{
      if(!confirm('هل أنت متأكد من إزالة صلاحيات المدير عن هذا الحساب؟'))return;
      button.disabled=true;
      const removed=await supabase.rpc('admin_remove_admin',{p_user_id:button.dataset.removeAdmin});
      if(removed.error){alert(removed.error.message);button.disabled=false;return;}
      renderTab('admins','تمت إزالة صلاحيات المدير.');
    }));
  }

  async function adminOverview(target) {
    const since=new Date(Date.now()-7*24*60*60*1000).toISOString();
    const [merchants,shops,products,pendingProducts,merchantApps,rates,orders,orders7d,pendingOrders,activeSubs,expiringSubs,pendingPayments,pendingReports]=await Promise.all([
      query(supabase.rpc('admin_list_merchants')),
      query(supabase.from('shops').select('id',{count:'exact',head:true}).eq('is_demo',false)),
      query(supabase.from('products').select('id',{count:'exact',head:true})),
      query(supabase.from('product_requests').select('id',{count:'exact',head:true}).eq('status','pending')),
      query(supabase.from('merchant_applications').select('id',{count:'exact',head:true}).eq('status','pending')),
      query(supabase.from('exchange_rates').select('id,rate,source,captured_at').eq('base_currency','USD').eq('quote_currency','SYP').eq('is_active',true).eq('is_demo',false).limit(1)),
      query(supabase.from('orders').select('id',{count:'exact',head:true})),
      query(supabase.from('orders').select('id',{count:'exact',head:true}).gte('created_at',since)),
      query(supabase.from('orders').select('id',{count:'exact',head:true}).eq('status','pending')),
      query(supabase.from('shop_subscriptions').select('id',{count:'exact',head:true}).eq('is_current',true).in('status',['active','trialing']).gt('ends_at',new Date().toISOString())),
      query(supabase.from('shop_subscriptions').select('id',{count:'exact',head:true}).eq('is_current',true).in('status',['active','trialing']).gt('ends_at',new Date().toISOString()).lte('ends_at',new Date(Date.now()+14*24*60*60*1000).toISOString())),
      query(supabase.from('subscription_payment_requests').select('id',{count:'exact',head:true}).in('status',['pending_review','pending_contact'])),
      query(supabase.from('product_shop_review_reports').select('id',{count:'exact',head:true}).eq('status','pending'))
    ]);
    const merchantCount=merchants.data?.length||0;
    const shopCount=shops.count||0;
    const productCount=products.count||0;
    const taskCount=(pendingProducts.count||0)+(merchantApps.count||0)+(pendingOrders.count||0)+(pendingPayments.count||0)+(pendingReports.count||0);
    target.innerHTML=shell('نظرة عامة على المنصة','مؤشرات تشغيلية مختصرة، مع إبراز الأعمال التي تحتاج إلى متابعة. الأرقام تخص بيانات المنصة الحالية.',
      '<div class="dash-heading"><div><strong>ملخص النشاط</strong><div class="muted">آخر تحديث عند فتح هذه الصفحة</div></div><span class="tag">'+taskCount+' مهام معلقة</span></div>'+
      stats([stat(merchantCount,'حسابات التجار'),stat(shopCount,'المتاجر الفعلية'),stat(productCount,'منتجات الكتالوج'),stat(orders.count||0,'إجمالي الطلبات'),stat(orders7d.count||0,'طلبات آخر 7 أيام'),stat(activeSubs.count||0,'اشتراكات سارية')])+
      '<div class="dash-heading" style="margin-top:20px"><div><strong>المهام التي تحتاج إلى إجراء</strong><div class="muted">اضغط للانتقال مباشرة إلى القسم المعني.</div></div></div>'+
      stats([stat(pendingOrders.count||0,'طلبات عملاء بانتظار المتجر'),stat(pendingProducts.count||0,'طلبات منتجات معلقة'),stat(merchantApps.count||0,'طلبات تجار معلقة'),...(primaryAdmin?[stat(pendingPayments.count||0,'طلبات دفع بانتظار المراجعة')]:[]),stat(pendingReports.count||0,'بلاغات تقييم معلقة'),stat(expiringSubs.count||0,'اشتراكات تنتهي خلال 14 يوماً')])+
      '<div class="dash-actions">'+
      '<button class="btn ghost" data-admin-go="allOrders">مراجعة الطلبات</button>'+
      '<button class="btn ghost" data-admin-go="requests">طلبات المنتجات</button>'+
      '<button class="btn ghost" data-admin-go="merchantApplications">طلبات التجار</button>'+
      (primaryAdmin?'<button class="btn ghost" data-admin-go="payments">طلبات الدفع</button>':'')+
      '<button class="btn ghost" data-admin-go="reviews">التقييمات والبلاغات</button>'+
      '<button class="btn ghost" data-admin-go="shops">المتاجر والاشتراكات</button>'+
      '</div>'+
      '<div class="dash-rate">'+(rates.data?.[0]?'<strong>سعر الصرف النشط: '+Number(rates.data[0].rate).toLocaleString('en-US')+' ل.س لكل دولار</strong><div class="muted">'+esc(rates.data[0].source)+' · '+dateText(rates.data[0].captured_at)+'</div>':'<strong>لا يوجد سعر صرف حقيقي نشط</strong><div class="muted">أضف السعر الذي تعتمد عليه قبل السماح للتجار بإدخال أسعار بالليرة.</div>')+'</div>'+
      '<div class="dash-actions"><button class="btn" id="adminRatesGo">إدارة سعر الصرف</button></div>');
    target.querySelectorAll('[data-admin-go]').forEach(button=>button.addEventListener('click',()=>selectTab(button.dataset.adminGo)));
    $('adminRatesGo').onclick=()=>selectTab('rates');
  }


  async function adminFinance(target) {
    if(!primaryAdmin){fail(target,new Error('هذه البيانات المالية متاحة للمالك الأساسي فقط.'));return;}
    const [summaryResult,paymentsResult,subscriptionsResult]=await Promise.all([
      query(supabase.rpc('admin_get_subscription_finance_summary')),
      query(supabase.from('subscription_payment_transactions')
        .select('id,amount_syp,payment_method,transaction_reference,paid_at,plan_code,admin_note,shops(name),profiles(display_name)')
        .eq('is_test',false).order('paid_at',{ascending:false}).limit(500)),
      query(supabase.rpc('admin_list_subscription_finance_details'))
    ]);
    const summary=summaryResult.data||{};
    const payments=paymentsResult.data||[];
    const subscriptions=subscriptionsResult.data||[];
    const syp=value=>Number(value||0).toLocaleString('ar-SY',{maximumFractionDigits:2})+' ل.س';
    const planName=code=>code==='yearly'?'سنوي':code==='monthly'?'شهري':'تجريبي';
    const methodName=method=>method==='shamcash'?'شام كاش':'واتساب / تواصل';
    const paymentRows=payments.map(item=>'<tr data-page-row data-search="'+esc([item.shops?.name,item.profiles?.display_name,item.plan_code,item.payment_method,item.transaction_reference].filter(Boolean).join(' ').toLowerCase())+'"><td>'+dateText(item.paid_at)+'</td><td><strong>'+esc(item.shops?.name||'متجر غير معروف')+'</strong><div class="muted">'+esc(item.profiles?.display_name||'')+'</div></td><td>'+planName(item.plan_code)+'</td><td>'+methodName(item.payment_method)+'</td><td><strong>'+syp(item.amount_syp)+'</strong></td><td>'+esc(item.transaction_reference||'—')+'</td></tr>').join('');
    const subscriptionRows=subscriptions.map(item=>'<tr><td>'+esc(item.shop_name||'متجر غير معروف')+'</td><td>'+planName(item.plan_code)+'</td><td>'+dateText(item.ends_at)+'</td><td>'+syp(item.price_syp)+'</td></tr>').join('');
    target.innerHTML=
      shell('الملخص المالي','الأرقام بالليرة السورية، وتُحتسب المبالغ المستلمة من عمليات الدفع التي أكدها المالك فقط.',
        stats([
          stat(syp(summary.total_received_syp),'إجمالي المبالغ المستلمة'),
          stat(syp(summary.received_this_month_syp),'المستلم هذا الشهر'),
          stat(syp(summary.current_subscription_value_syp),'القيمة الاسمية للاشتراكات السارية'),
          stat(summary.payments_count||0,'عمليات دفع مؤكدة'),
          stat(summary.pending_payment_count||0,'طلبات دفع قيد المراجعة'),
          stat(syp(summary.pending_payment_amount_syp),'مبالغ معلنة بانتظار التحقق')
        ])+
        '<div class="notice">تنبيه محاسبي: قيمة الاشتراكات السارية هي قيمة اسمية محفوظة عند التفعيل، وليست دليلاً على التحصيل. لا يُسجل أي مبلغ كإيراد إلا بعد تأكيد استلامه وتسجيله في سجل المدفوعات. التفعيل اليدوي لا يُسجل كدفعة.</div>')+
      shell('سجل المبالغ المستلمة','سجل تاريخي للدفعات المعتمدة، مع استبعاد المتاجر التجريبية.',
        tableToolsMarkup('financePaymentsTools','ابحث باسم المتجر أو التاجر أو رقم العملية...')+
        (paymentRows?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>تاريخ الاستلام</th><th>المتجر والتاجر</th><th>الخطة</th><th>طريقة الدفع</th><th>المبلغ</th><th>رقم العملية</th></tr></thead><tbody>'+paymentRows+'</tbody></table></div>':'<div class="empty">لا توجد دفعات مؤكدة بعد.</div>'))+
      shell('الاشتراكات السارية وقيمتها','تعرض قيمة الخطة المحفوظة وقت تفعيل الاشتراك، لا سعر الخطة الحالي.',
        '<div class="muted" style="margin-bottom:12px">عدد الاشتراكات السارية: '+(summary.active_subscription_count||0)+' · تنتهي خلال 14 يوماً: '+(summary.expiring_14d_count||0)+'</div>'+
        (subscriptionRows?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المتجر</th><th>الخطة</th><th>تاريخ الانتهاء</th><th>القيمة الاسمية</th></tr></thead><tbody>'+subscriptionRows+'</tbody></table></div>':'<div class="empty">لا توجد اشتراكات سارية.</div>'));
    bindTableTools(target,'financePaymentsTools');
  }

  async function adminReports(target) {
    if(!admin){fail(target,new Error('هذه التقارير متاحة للمديرين فقط.'));return;}
    const today=new Date();
    const endDate=today.toISOString().slice(0,10);
    const startDate=new Date(today.getTime()-29*24*60*60*1000).toISOString().slice(0,10);
    target.innerHTML=shell('التقارير والتصدير','تقارير تشغيلية بفترة زمنية محددة. قيمة الطلبات ليست إيراداً للمنصة؛ الإيرادات تعرض من سجل الدفعات المؤكدة فقط. تستبعد التقارير المتاجر الموسومة تجريبية، لكن السجلات القديمة غير الموسومة قد تظل بيانات اختبار.',
      '<form id="reportsFilters" class="formgrid">'+
      field('من تاريخ','reportFrom','date',startDate,'required')+
      field('إلى تاريخ','reportTo','date',endDate,'required')+
      '<div class="full"><button class="btn" type="submit">تحديث التقارير</button><span class="muted" id="reportsPeriodHint">يتم تضمين يوم النهاية كاملاً.</span></div></form>'+
      '<div id="reportsResult"><div class="empty">جارٍ تحميل التقارير…</div></div>');
    const result=$('reportsResult');
    const csvCell=value=>{
      let textValue=String(value??'');
      if(/^[\s]*[=+\-@]/.test(textValue))textValue="'"+textValue;
      return '"'+textValue.replace(/"/g,'""')+'"';
    };
    const downloadCsv=(filename,headers,rows)=>{
      const csv='\uFEFF'+[headers,...rows].map(row=>row.map(csvCell).join(',')).join('\r\n');
      const blob=new Blob([csv],{type:'text/csv;charset=utf-8;'});
      const url=URL.createObjectURL(blob);
      const link=document.createElement('a');link.href=url;link.download=filename;document.body.appendChild(link);link.click();link.remove();URL.revokeObjectURL(url);
    };
    const table=(title,subtitle,id,headers,rows,exportName,exportRows)=>{
      const body=rows.length
        ? '<div class="table-scroll"><table class="admin-data-table"><thead><tr>'+headers.map(x=>'<th>'+x[0]+'</th>').join('')+'</tr></thead><tbody>'+rows.map(row=>'<tr data-page-row data-search="'+esc(row.search||'')+'">'+row.cells.map(cell=>'<td>'+cell+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>'
        : '<div class="empty">لا توجد بيانات ضمن الفترة المحددة.</div>';
      return shell(title,subtitle,
        '<div class="dash-actions"><button type="button" class="btn ghost" data-report-export="'+exportName+'">تنزيل CSV المتوافق مع Excel</button></div>'+
        (rows.length?tableToolsMarkup(id,'ابحث في التقرير...'):'')+body);
    };
    const exportData={};
    const load=async()=>{
      const from=$('reportFrom').value,to=$('reportTo').value;
      if(!from||!to||from>to){result.innerHTML=note('تحقق من تاريخ البداية والنهاية.','error');return;}
      const fromIso=new Date(from+'T00:00:00').toISOString();
      const toDate=new Date(to+'T00:00:00');toDate.setDate(toDate.getDate()+1);
      const toIso=toDate.toISOString();
      result.innerHTML='<div class="empty">جارٍ إعداد التقارير…</div>';
      try{
        const response=await query(supabase.rpc('admin_get_operational_reports',{p_from:fromIso,p_to:toIso}));
        const data=response.data||{},summary=data.summary||{};
        const orderRows=(data.orders||[]).map(item=>({
          search:[item.order_code,item.shop_name,item.customer_name,item.status].join(' ').toLocaleLowerCase(),
          cells:['<strong>'+esc(item.order_code)+'</strong>',dateText(item.created_at),esc(item.shop_name),esc(item.customer_name),esc(orderStatusText(item.status)),money(item.total_usd)]
        }));
        const shopRows=(data.shops||[]).map(item=>({
          search:[item.name,item.owner_name,item.city,item.area,item.status].join(' ').toLocaleLowerCase(),
          cells:['<strong>'+esc(item.name)+'</strong>',esc(item.owner_name),esc([item.city,item.area].filter(Boolean).join(' / ')||'—'),esc(statusText(item.status)),Number(item.offers_count||0),Number(item.orders_count||0),dateText(item.created_at)]
        }));
        const categoryRows=(data.products_by_category||[]).map(item=>({search:item.category||'',cells:[esc(item.category||'غير مصنف'),Number(item.products_count||0)]}));
        const userRows=(data.users||[]).map(item=>({
          search:[item.display_name,item.account_type].join(' ').toLocaleLowerCase(),
          cells:[esc(item.display_name||'—'),esc(item.account_type==='merchant'?'تاجر':'مستخدم'),dateText(item.created_at)]
        }));
        const statusRows=(data.orders_by_status||[]).map(item=>'<span class="tag" style="margin:3px">'+esc(orderStatusText(item.status))+' · '+Number(item.count||0)+'</span>').join('')||'<span class="muted">لا توجد طلبات.</span>';
        exportData.orders={headers:['رقم الطلب','تاريخ الإنشاء','المتجر','اسم العميل','الحالة','قيمة الطلب USD'],rows:(data.orders||[]).map(x=>[x.order_code,x.created_at,x.shop_name,x.customer_name,orderStatusText(x.status),x.total_usd])};
        exportData.shops={headers:['المتجر','مالك المتجر','المدينة / المنطقة','الحالة','العروض النشطة','طلبات الفترة','تاريخ الإنشاء'],rows:(data.shops||[]).map(x=>[x.name,x.owner_name,[x.city,x.area].filter(Boolean).join(' / '),statusText(x.status),x.offers_count,x.orders_count,x.created_at])};
        exportData.categories={headers:['القسم','عدد المنتجات المضافة'],rows:(data.products_by_category||[]).map(x=>[x.category,x.products_count])};
        exportData.users={headers:['الاسم الظاهر','نوع الحساب','تاريخ التسجيل'],rows:(data.users||[]).map(x=>[x.display_name,x.account_type==='merchant'?'تاجر':'مستخدم',x.created_at])};
        result.innerHTML=
          shell('ملخص الفترة','من '+esc(from)+' إلى '+esc(to)+' · تعرض الجداول حتى 500 سجل لكل تقرير.',
            note('تنبيه: لا توجد علامة اختبار موحدة لكل السجلات التاريخية. راجع البيانات التجريبية القديمة قبل اعتماد هذه الأرقام كمؤشرات سوق فعلية.','')+
            stats([
              stat(summary.orders_count||0,'الطلبات'),
              stat(money(summary.orders_value_usd),'قيمة الطلبات بالدولار'),
              stat(summary.completed_orders||0,'طلبات مكتملة'),
              stat(summary.pending_orders||0,'طلبات بانتظار المتجر'),
              stat(summary.shops_created||0,'متاجر أُنشئت'),
              stat(summary.active_shops||0,'متاجر نشطة حالياً'),
              stat(summary.products_created||0,'منتجات أُضيفت'),
              stat(summary.offers_created||0,'عروض أُنشئت'),
              stat(summary.new_merchants||0,'حسابات تجار جديدة'),
              stat(summary.new_customers||0,'حسابات مستخدمين جديدة')
            ])+
            '<div style="margin-top:14px"><strong>حالات الطلبات</strong><div style="margin-top:8px">'+statusRows+'</div></div>')+
          table('تفاصيل الطلبات','قيمة الطلب تعكس طلب العميل لدى المتجر، ولا تعني تحصيلاً مالياً للمنصة.','reportOrdersTools',[['رقم الطلب'],['التاريخ'],['المتجر'],['العميل'],['الحالة'],['القيمة USD']],orderRows,'orders')+
          table('المتاجر والفروع','المتاجر غير التجريبية التي أُنشئت خلال الفترة. لا تتضمن أرقام اتصال أو بيانات حساسة.','reportShopsTools',[['المتجر'],['المالك'],['المدينة / المنطقة'],['الحالة'],['العروض النشطة'],['طلبات الفترة'],['تاريخ الإنشاء']],shopRows,'shops')+
          table('المنتجات حسب القسم','عدد المنتجات التي أُضيفت إلى الكتالوج خلال الفترة.','reportCategoriesTools',[['القسم'],['عدد المنتجات']],categoryRows,'categories')+
          table('تسجيلات الحسابات','الحسابات التي أُنشئت خلال الفترة، دون البريد أو الهاتف.','reportUsersTools',[['الاسم الظاهر'],['نوع الحساب'],['تاريخ التسجيل']],userRows,'users');
        if(orderRows.length)bindTableTools(result,'reportOrdersTools');
        if(shopRows.length)bindTableTools(result,'reportShopsTools');
        if(categoryRows.length)bindTableTools(result,'reportCategoriesTools');
        if(userRows.length)bindTableTools(result,'reportUsersTools');
        result.querySelectorAll('[data-report-export]').forEach(button=>button.addEventListener('click',()=>{
          const key=button.dataset.reportExport,entry=exportData[key];if(!entry)return;
          downloadCsv('jawal-'+key+'-'+from+'-'+to+'.csv',entry.headers,entry.rows);
        }));
        if(primaryAdmin){
          const finance=await query(supabase.rpc('admin_get_finance_report',{p_from:fromIso,p_to:toIso}));
          const fd=finance.data||{},fs=fd.summary||{};
          exportData.payments={headers:['تاريخ الاستلام','المتجر','التاجر','الخطة','طريقة الدفع','المبلغ SYP','مرجع العملية'],rows:(fd.payments||[]).map(x=>[x.paid_at,x.shop_name,x.merchant_name,x.plan_code,x.payment_method,x.amount_syp,x.transaction_reference])};
          const financeRows=(fd.payments||[]).map(x=>'<tr data-page-row data-search="'+esc([x.shop_name,x.merchant_name,x.transaction_reference].join(' ').toLocaleLowerCase())+'"><td>'+dateText(x.paid_at)+'</td><td>'+esc(x.shop_name)+'</td><td>'+esc(x.merchant_name||'')+'</td><td>'+esc(x.plan_code)+'</td><td>'+esc(x.payment_method)+'</td><td><strong>'+Number(x.amount_syp||0).toLocaleString('ar-SY')+' ل.س</strong></td><td>'+esc(x.transaction_reference||'—')+'</td></tr>').join('');
          result.insertAdjacentHTML('beforeend',shell('الملخص المالي للمالك فقط','المبالغ التي تم تأكيد استلامها فعلياً ضمن الفترة. لا تدخل طلبات الدفع المعلقة أو الاشتراكات المجانية في الإيراد.',
            stats([stat(Number(fs.received_syp||0).toLocaleString('ar-SY')+' ل.س','المبالغ المستلمة'),stat(fs.payments_count||0,'دفعات مؤكدة'),stat(fs.pending_payment_count||0,'طلبات دفع معلقة')])+
            '<div class="dash-actions"><button type="button" class="btn ghost" data-report-export="payments">تنزيل سجل الدفعات CSV</button></div>'+
            (financeRows?tableToolsMarkup('reportPaymentsTools','ابحث باسم المتجر أو التاجر أو المرجع...')+'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>تاريخ الاستلام</th><th>المتجر</th><th>التاجر</th><th>الخطة</th><th>طريقة الدفع</th><th>المبلغ</th><th>المرجع</th></tr></thead><tbody>'+financeRows+'</tbody></table></div>':'<div class="empty">لا توجد دفعات مؤكدة ضمن الفترة.</div>')));
          if(financeRows)bindTableTools(result,'reportPaymentsTools');
          result.querySelectorAll('[data-report-export="payments"]').forEach(button=>button.addEventListener('click',()=>{
            const entry=exportData.payments;downloadCsv('jawal-payments-'+from+'-'+to+'.csv',entry.headers,entry.rows);
          }));
        }
      }catch(error){result.innerHTML=note(error?.message||'تعذر تحميل التقارير. تحقق من الصلاحيات والاتصال.','error');}
    };
    $('reportsFilters').addEventListener('submit',event=>{event.preventDefault();load();});
    await load();
  }

  async function adminOperators(target) {
    const [opResult, serviceResult] = await Promise.all([
      query(supabase.from('mobile_operators').select('*').order('name')),
      query(supabase.from('operator_services').select('*').order('created_at',{ascending:false}))
    ]);
    const operators=opResult.data||[], services=serviceResult.data||[];
    const types=[['package','باقة'],['offer','عرض'],['activation_code','كود تفعيل'],['instruction','تعليمات']];
    const categories=[['internet','إنترنت'],['messages','رسائل'],['minutes','دقائق'],['bundles','شاملة'],['other','أخرى']];
    const durations=[['daily','يومي'],['weekly','أسبوعي'],['monthly','شهري'],['other','مدة خاصة'],['unspecified','غير محددة']];
    const methods=[['dial','لوحة الاتصال (USSD)'],['sms','رسالة SMS'],['app','تطبيق'],['link','رابط'],['none','بدون تفعيل مباشر']];
    const selectOptions=(items,value)=>items.map(x=>'<option value="'+x[0]+'" '+(value===x[0]?'selected':'')+'>'+x[1]+'</option>').join('');
    const currency=(v)=>'<option value="SYP" '+(v==='SYP'?'selected':'')+'>ليرة سورية</option><option value="USD" '+(v==='USD'?'selected':'')+'>دولار أمريكي</option>';
    target.innerHTML=shell('شركات الاتصالات','إدارة شركات الاتصالات وخدماتها. لا تظهر البيانات للجمهور إلا بعد النشر وتسجيل مصدر وتاريخ تحقق.',
      stats([stat(operators.length,'الشركات'),stat(services.length,'الخدمات'),stat(services.filter(x=>x.is_published&&!x.is_demo).length,'منشورة'),stat(services.filter(x=>x.is_demo).length,'تجريبية')])+
      '<form id="opCreate" class="formgrid">'+field('اسم الشركة','opName','text','','required maxlength="100"')+field('المعرّف النصي بالإنجليزية','opSlug','text','','required maxlength="100"')+field('رابط الشعار','opLogo','url','','')+'<div class="full"><button class="btn">إضافة شركة</button><span id="opMsg"></span></div></form>'+
      '<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>الشركة</th><th>الحالة</th><th>النوع</th><th>إجراء</th></tr></thead><tbody>'+
      operators.map(o=>'<tr><td>'+esc(o.name)+'<div class="muted">'+esc(o.slug)+'</div></td><td>'+(o.is_active?'نشطة':'موقوفة')+'</td><td>'+(o.is_demo?'تجريبية':'حقيقية')+'</td><td><button type="button" class="btn ghost" data-op-toggle="'+o.id+'" data-active="'+o.is_active+'">'+(o.is_active?'إيقاف':'تفعيل')+'</button></td></tr>').join('')+
      '</tbody></table></div>');
    $('opCreate').addEventListener('submit',async e=>{
      e.preventDefault();const btn=e.currentTarget.querySelector('button');btn.disabled=true;
      const slug=$('opSlug').value.trim().toLowerCase().replace(/[^a-z0-9-]/g,'-');
      const r=await supabase.from('mobile_operators').insert({name:$('opName').value.trim(),slug,logo_url:$('opLogo').value.trim()||null,is_active:true,is_demo:false});
      $('opMsg').innerHTML=note(r.error?.message||'تمت إضافة الشركة.',''+(r.error?'error':'ok'));
      if(!r.error)renderTab('operators','تمت إضافة الشركة.');else btn.disabled=false;
    });
    target.querySelectorAll('[data-op-toggle]').forEach(btn=>btn.addEventListener('click',async()=>{
      btn.disabled=true;const r=await supabase.from('mobile_operators').update({is_active:btn.dataset.active!=='true'}).eq('id',btn.dataset.opToggle);
      if(r.error){alert(r.error.message);btn.disabled=false;return;}renderTab('operators','تم تحديث حالة الشركة.');
    }));
    target.insertAdjacentHTML('beforeend',shell('إضافة باقة أو خدمة','استخدم معلومات موثوقة وحديثة. النشر يتطلب رابط مصدر وتاريخ تحقق.',
      '<form id="operatorServiceForm" class="formgrid">'+
      '<div><label class="label" for="osOperator">الشركة</label><select class="field" id="osOperator" required>'+options(operators.filter(o=>!o.is_demo),'id','name')+'</select></div>'+
      '<div><label class="label" for="osType">نوع السجل</label><select class="field" id="osType">'+selectOptions(types,'package')+'</select></div>'+
      '<div><label class="label" for="osCategory">تصنيف الباقة</label><select class="field" id="osCategory">'+selectOptions(categories,'internet')+'</select></div>'+
      '<div><label class="label" for="osDuration">مدة الباقة</label><select class="field" id="osDuration">'+selectOptions(durations,'unspecified')+'</select></div>'+
      field('اسم الخدمة','osTitle','text','','required maxlength="160"')+
      '<div><label class="label" for="osDesc">الوصف</label><textarea class="field" id="osDesc" rows="3" maxlength="2000"></textarea></div>'+
      '<div><label class="label" for="osMethod">طريقة التفعيل</label><select class="field" id="osMethod">'+selectOptions(methods,'dial')+'</select></div>'+
      field('كود USSD','osCode','text','','maxlength="120" dir="ltr"')+
      field('رقم استقبال SMS أو رابط التفعيل','osTarget','text','','maxlength="500"')+
      '<div class="full"><label class="label" for="osMessage">نص رسالة SMS الجاهزة (إن وجد)</label><textarea class="field" id="osMessage" rows="2" maxlength="1000"></textarea></div>'+
      field('السعر','osPrice','number','','min="0" step="any"')+
      '<div><label class="label" for="osCurrency">العملة</label><select class="field" id="osCurrency">'+currency('SYP')+'</select></div>'+
      field('الصلاحية','osValidity','text','','maxlength="120"')+
      field('رابط المصدر الرسمي','osSource','url','','')+
      field('تاريخ آخر تحقق','osVerified','datetime-local','','')+
      '<div class="full"><label><input type="checkbox" id="osPublish"> نشر للمستخدمين</label></div>'+
      '<div class="full"><button class="btn" type="submit">حفظ الخدمة</button><span id="osMsg"></span></div></form>'));
    $('operatorServiceForm').addEventListener('submit',async e=>{
      e.preventDefault();const btn=e.currentTarget.querySelector('button');btn.disabled=true;
      const price=$('osPrice').value,source=$('osSource').value.trim(),verified=$('osVerified').value,publish=$('osPublish').checked;
      if(publish&&(!source||!verified)){ $('osMsg').innerHTML=note('أضف رابط المصدر وتاريخ التحقق قبل النشر.','error');btn.disabled=false;return; }
      const payload={operator_id:$('osOperator').value,service_type:$('osType').value,service_category:$('osCategory').value,duration_tag:$('osDuration').value,activation_method:$('osMethod').value,activation_target:$('osTarget').value.trim()||null,activation_message:$('osMessage').value.trim()||null,title:$('osTitle').value.trim(),description:$('osDesc').value.trim()||null,activation_code:$('osCode').value.trim()||null,price_amount:price===''?null:Number(price),price_currency:price===''?null:$('osCurrency').value,validity:$('osValidity').value.trim()||null,source_url:source||null,verified_at:verified?new Date(verified).toISOString():null,is_published:publish,is_demo:false};
      const r=await supabase.from('operator_services').insert(payload);
      $('osMsg').innerHTML=note(r.error?.message||'تم حفظ الخدمة.',''+(r.error?'error':'ok'));
      if(!r.error)renderTab('operators','تم حفظ الخدمة.');else btn.disabled=false;
    });
    target.insertAdjacentHTML('beforeend',shell('الخدمات المسجلة','يمكن نشر الخدمة أو إخفاؤها أو حذفها. لا يمكن نشر السجلات التجريبية.',
      tableToolsMarkup('operatorServicesTools','ابحث باسم الخدمة أو الشركة أو الكود...')+
      (services.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>الخدمة</th><th>الشركة</th><th>النوع</th><th>السعر</th><th>الحالة</th><th>إجراء</th></tr></thead><tbody>'+
      services.map(s=>{
        const op=operators.find(o=>o.id===s.operator_id);
        const edit='<details><summary>تعديل البيانات</summary><form class="operator-edit-form" data-service-edit="'+s.id+'"><input class="field" name="title" required maxlength="160" value="'+esc(s.title)+'" placeholder="اسم الخدمة"><textarea class="field" name="description" rows="2" maxlength="2000" placeholder="الوصف">'+esc(s.description||'')+'</textarea><select class="field" name="service_category">'+selectOptions(categories,s.service_category||'other')+'</select><select class="field" name="duration_tag">'+selectOptions(durations,s.duration_tag||'unspecified')+'</select><select class="field" name="activation_method">'+selectOptions(methods,s.activation_method||'dial')+'</select><input class="field" name="activation_code" value="'+esc(s.activation_code||'')+'" placeholder="كود USSD" dir="ltr"><input class="field" name="activation_target" value="'+esc(s.activation_target||'')+'" placeholder="رقم SMS أو رابط"><textarea class="field" name="activation_message" rows="2" placeholder="رسالة SMS">'+esc(s.activation_message||'')+'</textarea><input class="field" name="price_amount" type="number" min="0" step="any" value="'+(s.price_amount??'')+'" placeholder="السعر"><select class="field" name="price_currency">'+currency(s.price_currency||'SYP')+'</select><input class="field" name="validity" value="'+esc(s.validity||'')+'" placeholder="الصلاحية"><input class="field" name="source_url" type="url" value="'+esc(s.source_url||'')+'" placeholder="رابط المصدر"><input class="field" name="verified_at" type="datetime-local" value="'+(s.verified_at?new Date(s.verified_at).toISOString().slice(0,16):'')+'"><label class="full"><input type="checkbox" name="is_published" '+(s.is_published?'checked':'')+'> نشر الخدمة</label><button class="btn full" type="submit">حفظ التعديلات</button></form></details>';
        return '<tr data-page-row data-search="'+esc([s.title,s.description,s.activation_code,op?.name].filter(Boolean).join(' ').toLowerCase())+'"><td><strong>'+esc(s.title)+'</strong>'+edit+(s.description?'<div class="muted">'+esc(s.description)+'</div>':'')+(s.activation_code?'<div dir="ltr">'+esc(s.activation_code)+'</div>':'')+'</td><td>'+esc(op?.name||'—')+(s.is_demo?' · تجريبي':'')+'</td><td>'+esc(types.find(t=>t[0]===s.service_type)?.[1]||s.service_type)+'</td><td>'+(s.price_amount==null?'—':Number(s.price_amount).toLocaleString('en-US')+' '+(s.price_currency==='SYP'?'ل.س':'دولار'))+'</td><td>'+(s.verified_at?'تحقق '+new Date(s.verified_at).toLocaleDateString('ar-SY'):'غير متحقق')+'<div class="muted">'+(s.is_published?'منشور':'مسودة')+'</div></td><td><button class="btn ghost" type="button" data-service-toggle="'+s.id+'" data-published="'+s.is_published+'">'+(s.is_published?'إخفاء':'نشر')+'</button> <button class="btn danger" type="button" data-service-delete="'+s.id+'">حذف</button></td></tr>';
      }).join('')+'</tbody></table></div>':'<div class="empty">لا توجد خدمات مسجلة.</div>')));
    bindTableTools(target,'operatorServicesTools');
    target.querySelectorAll('[data-service-edit]').forEach(form=>form.addEventListener('submit',async e=>{
      e.preventDefault();const f=e.currentTarget,fd=new FormData(f),price=String(fd.get('price_amount')||''),source=String(fd.get('source_url')||'').trim(),verified=String(fd.get('verified_at')||''),publish=f.elements.is_published.checked;
      if(publish&&(!source||!verified)){alert('لا يمكن نشر خدمة دون رابط مصدر وتاريخ تحقق.');return;}
      const payload={title:String(fd.get('title')).trim(),description:String(fd.get('description')||'').trim()||null,service_category:String(fd.get('service_category')),duration_tag:String(fd.get('duration_tag')),activation_method:String(fd.get('activation_method')),activation_target:String(fd.get('activation_target')||'').trim()||null,activation_message:String(fd.get('activation_message')||'').trim()||null,activation_code:String(fd.get('activation_code')||'').trim()||null,price_amount:price===''?null:Number(price),price_currency:price===''?null:String(fd.get('price_currency')),validity:String(fd.get('validity')||'').trim()||null,source_url:source||null,verified_at:verified?new Date(verified).toISOString():null,is_published:publish};
      const button=f.querySelector('button[type="submit"]');button.disabled=true;
      const result=await supabase.from('operator_services').update(payload).eq('id',f.dataset.serviceEdit);
      if(result.error){alert(result.error.message);button.disabled=false;return;}renderTab('operators','تم تحديث بيانات الخدمة.');
    }));
    target.querySelectorAll('[data-service-toggle]').forEach(btn=>btn.addEventListener('click',async()=>{
      const row=services.find(x=>x.id===btn.dataset.serviceToggle),publish=btn.dataset.published!=='true';
      if(publish&&(!row?.source_url||!row?.verified_at||row?.is_demo)){alert('لا يمكن نشر خدمة تجريبية أو خدمة بلا مصدر وتاريخ تحقق.');return;}
      btn.disabled=true;const r=await supabase.from('operator_services').update({is_published:publish}).eq('id',btn.dataset.serviceToggle);
      if(r.error){alert(r.error.message);btn.disabled=false;return;}renderTab('operators','تم تحديث النشر.');
    }));
    target.querySelectorAll('[data-service-delete]').forEach(btn=>btn.addEventListener('click',async()=>{
      if(!confirm('هل تريد حذف هذه الخدمة؟'))return;btn.disabled=true;
      const r=await supabase.from('operator_services').delete().eq('id',btn.dataset.serviceDelete);
      if(r.error){alert(r.error.message);btn.disabled=false;return;}renderTab('operators','تم حذف الخدمة.');
    }));
  }

  async function adminRates(target) {
    const rates=await query(supabase.from('exchange_rates').select('id,base_currency,quote_currency,rate,source,captured_at,is_active,is_demo').order('created_at',{ascending:false}).limit(50));
    const active=rates.data.find(x=>x.base_currency==='USD'&&x.quote_currency==='SYP'&&x.is_active&&!x.is_demo);
    target.innerHTML=shell('إدارة سعر الصرف','أدخل السعر المعتمد يدوياً. السعر الجديد يحفظ كسجل مستقل مع مصدر وتاريخ، ثم يصبح هو النشط.',
      (active?note('السعر النشط حالياً: '+Number(active.rate).toLocaleString('en-US')+' ل.س لكل 1 دولار — '+esc(active.source),'ok'):note('لا يوجد سعر حقيقي نشط. لن يستطيع التاجر تحويل أسعار SYP إلى USD حتى إضافة سعر صالح.','error'))+
      '<form id="rateForm" class="formgrid">'+field('سعر 1 دولار بالليرة السورية','rateValue','number','','required min="0.000001" step="any"')+
      field('مصدر السعر (مثلاً: تسعير الإدارة)','rateSource','text','','required')+
      '<div><label class="label">تاريخ ووقت اعتماد السعر</label><input class="field" id="rateDate" type="datetime-local" required value="'+new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,16)+'"></div>'+
      '<div class="full"><button class="btn" type="submit" id="saveRateButton">اعتماد السعر وتفعيله</button><span id="rateMessage" role="status" aria-live="polite"></span></div></form>');
    target.insertAdjacentHTML('beforeend',shell('سجل أسعار الصرف','السجلات التجريبية لا تدخل في حساب أسعار التجار.',
      rates.data.length?'<div class="dash-list">'+rates.data.map(item=>'<div class="dash-row"><div><strong>1 USD = '+Number(item.rate).toLocaleString('en-US')+' SYP</strong><div class="muted">'+esc(item.source)+' · '+dateText(item.captured_at)+'</div></div><span class="tag">'+(item.is_demo?'تجريبي':item.is_active?'نشط':'غير نشط')+'</span></div>').join('')+'</div>':'<div class="empty">لا توجد سجلات لأسعار الصرف.</div>'));
    const rateForm=$('rateForm');
    rateForm.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=$('saveRateButton')||rateForm.querySelector('button[type="submit"]');
      const message=$('rateMessage');
      const rate=Number($('rateValue').value);
      const source=$('rateSource').value.trim();
      const dateValue=$('rateDate').value;
      if(!Number.isFinite(rate)||rate<=0||!source||!dateValue){
        message.innerHTML=note('أدخل سعراً موجباً ومصدراً واضحاً وتاريخاً صالحاً.','error');
        return;
      }
      const capturedDate=new Date(dateValue);
      if(Number.isNaN(capturedDate.getTime())){
        message.innerHTML=note('تاريخ اعتماد السعر غير صالح. اختر التاريخ والوقت مجدداً.','error');
        return;
      }
      button.disabled=true;
      button.textContent='جارٍ اعتماد السعر…';
      message.innerHTML='';
      try{
        const saved=await supabase.rpc('admin_set_usd_syp_rate',{
          p_rate:rate,
          p_source:source,
          p_captured_at:capturedDate.toISOString()
        });
        if(saved.error) throw saved.error;
        message.innerHTML=note('تم اعتماد سعر الصرف وتفعيله بنجاح.','ok');
        await renderTab('rates','تم اعتماد سعر الصرف وتحديث السجل.');
      }catch(error){
        message.innerHTML=note('تعذر حفظ سعر الصرف: '+(error?.message||'خطأ غير معروف')+(error?.code?' ('+error.code+')':''),'error');
      }finally{
        if(button.isConnected){
          button.disabled=false;
          button.textContent='اعتماد السعر وتفعيله';
        }
      }
    });
  }
  async function adminMerchantApplications(target) {
    const applications=await query(supabase.from('merchant_applications')
      .select('id,user_id,requested_shop_name,contact_phone,city,address,description,status,admin_note,created_at,reviewed_at')
      .order('created_at',{ascending:false}).limit(200));
    const ids=[...new Set(applications.data.map(item=>item.user_id))];
    const profiles=ids.length?await query(supabase.rpc('admin_get_profiles_for_users',{p_user_ids:ids})):{data:[]};
    const profileMap=new Map((profiles.data||[]).map(item=>[item.id,item]));
    const statusLabel={pending:'بانتظار المراجعة',approved:'تمت الموافقة',rejected:'مرفوض'};
    const rows=applications.data.map(item=>{
      const applicant=profileMap.get(item.user_id)||{};
      return '<tr data-page-row data-search="'+esc([item.requested_shop_name,applicant.display_name,item.contact_phone,applicant.phone,item.city,item.address,item.status].filter(Boolean).join(' ').toLowerCase())+'"><td><strong>'+esc(item.requested_shop_name)+'</strong><div class="muted">'+esc(applicant.display_name||'مستخدم')+' · '+esc(item.contact_phone||applicant.phone||'')+'</div><div class="muted">'+esc([item.city,item.address].filter(Boolean).join(' · '))+'</div><div class="muted">'+esc(item.description||'')+'</div></td><td>'+dateText(item.created_at)+'</td><td><span class="tag">'+statusLabel[item.status]+'</span>'+(item.admin_note?'<div class="muted">ملاحظة: '+esc(item.admin_note)+'</div>':'')+'</td><td>'+(item.status==='pending'?'<div class="review-controls" data-application="'+item.id+'"><input class="field application-note" maxlength="1000" placeholder="ملاحظة / سبب الرفض"><button class="btn application-approve">موافقة</button><button class="btn danger application-reject">رفض</button><div class="application-message" role="status" aria-live="polite"></div></div>':'—')+'</td></tr>';
    }).join('');
    target.innerHTML=shell('طلبات إنشاء حسابات التجار','لا يحصل صاحب الطلب على صلاحيات التاجر قبل اعتماد الإدارة.',
      tableToolsMarkup('merchantApplicationsTools','ابحث باسم المتجر أو التاجر أو الهاتف أو المنطقة...')+
      (rows?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المتجر وصاحب الطلب</th><th>تاريخ الطلب</th><th>الحالة</th><th>الإجراء</th></tr></thead><tbody>'+rows+'</tbody></table></div>':'<div class="empty">لا توجد طلبات حساب تاجر حتى الآن.</div>'));
    bindTableTools(target,'merchantApplicationsTools');
    target.querySelectorAll('[data-application]').forEach(card=>{
      const review=async(action,button)=>{
        button.disabled=true;
        const noteValue=card.querySelector('.application-note')?.value.trim()||null;
        const result=await supabase.rpc('admin_review_merchant_application',{p_application_id:card.dataset.application,p_action:action,p_admin_note:noteValue});
        if(result.error){card.querySelector('.application-message').innerHTML=note(result.error.message,'error');button.disabled=false;return;}
        renderTab('merchantApplications',action==='approve'?'تمت الموافقة على طلب التاجر وتفعيل صلاحياته.':'تم رفض طلب حساب التاجر.');
      };
      card.querySelector('.application-approve')?.addEventListener('click',event=>review('approve',event.currentTarget));
      card.querySelector('.application-reject')?.addEventListener('click',event=>review('reject',event.currentTarget));
    });
  }
  async function adminRequests(target) {
    const [requests,cats]=await Promise.all([
      query(supabase.from('product_requests').select('id,product_name,brand_name,details,status,admin_note,created_at,requested_by,category_id,product_id,categories(name_ar)').order('created_at',{ascending:false}).limit(200)),
      query(supabase.from('categories').select('id,name_ar').order('sort_order'))
    ]);
    if(!Array.isArray(requests.data)) throw new Error('لم تُرجع قاعدة البيانات قائمة طلبات صالحة.');
    const rows=requests.data.map(item=>'<tr data-page-row data-search="'+esc([item.product_name,item.brand_name,item.categories?.name_ar,item.details,item.status].filter(Boolean).join(' ').toLowerCase())+'"><td><strong>'+esc(item.product_name)+'</strong><div class="muted">'+esc(item.brand_name||'بدون علامة')+' · '+esc(item.categories?.name_ar||'قسم غير محدد')+'</div><div class="muted">'+esc(item.details||'لا توجد تفاصيل إضافية')+'</div>'+(item.product_id?'<div class="muted">المنتج المرتبط: '+esc(item.product_id)+'</div>':'')+'</td><td>'+dateText(item.created_at)+'</td><td><span class="tag">'+statusText(item.status)+'</span>'+(item.admin_note?'<div class="muted">ملاحظة: '+esc(item.admin_note)+'</div>':'')+'</td><td>'+(item.status==='pending'?'<div class="review-controls request-review" data-request="'+item.id+'"><label class="label">القسم لاعتماد المنتج</label><select class="field review-category" required><option value="">اختر القسم</option>'+options(cats.data||[],'id','name_ar',item.category_id)+'</select><input class="field review-note" maxlength="1000" placeholder="ملاحظة / سبب الرفض"><button class="btn review-approve">اعتماد وإنشاء</button><button class="btn danger review-reject">رفض الطلب</button></div>':'—')+'</td></tr>').join('');
    target.innerHTML=shell('طلبات إضافة المنتجات','مراجعة الطلب تنشئ المنتج وتحدّث الطلب في عملية واحدة، وتربط الطلب بمنتج مطابق موجود إن وجد.',
      tableToolsMarkup('productRequestsTools','ابحث باسم المنتج أو العلامة أو التفاصيل...')+
      (rows?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المنتج المطلوب</th><th>تاريخ الطلب</th><th>الحالة</th><th>المراجعة</th></tr></thead><tbody>'+rows+'</tbody></table></div>':'<div class="empty">لا توجد طلبات حتى الآن.</div>'));
    bindTableTools(target,'productRequestsTools');
    target.querySelectorAll('.request-review').forEach(card=>{
      const id=card.dataset.request;
      card.querySelector('.review-approve')?.addEventListener('click',async()=>{
        const category=card.querySelector('.review-category').value;
        if(!category){alert('اختر القسم أولاً.');return;}
        const button=card.querySelector('.review-approve');button.disabled=true;
        const reviewed=await supabase.rpc('admin_review_product_request',{p_request_id:id,p_action:'approve',p_category_id:Number(category),p_admin_note:card.querySelector('.review-note').value.trim()||null});
        if(reviewed.error){alert(reviewed.error.message);button.disabled=false;return;}
        renderTab('requests','تم تحديث حالة طلب المنتج.');
      });
      card.querySelector('.review-reject')?.addEventListener('click',async()=>{
        const button=card.querySelector('.review-reject');button.disabled=true;
        const reviewed=await supabase.rpc('admin_review_product_request',{p_request_id:id,p_action:'reject',p_category_id:null,p_admin_note:card.querySelector('.review-note').value.trim()||null});
        if(reviewed.error){alert(reviewed.error.message);button.disabled=false;return;}
        renderTab('requests','تم تحديث حالة طلب المنتج.');
      });
    });
  }
  async function adminProducts(target) {
    const [cats,brands,products,compatibility]=await Promise.all([
      query(supabase.from('categories').select('id,parent_id,name_ar,slug').order('sort_order')),
      query(supabase.from('brands').select('id,name').order('name')),
      query(supabase.from('products').select('id,name,model,status,created_at,category_id,brand_id,description,specs,image_url,release_year,categories(name_ar),brands(name)').order('created_at',{ascending:false}).limit(500)),
      query(supabase.from('accessory_compatibility').select('accessory_id,phone_id'))
    ]);
    const variants=products.data.length
      ? await query(supabase.from('product_variants').select('id,product_id,label,storage_gb,ram_gb,color').in('product_id',products.data.map(p=>p.id)).order('label'))
      : {data:[]};
    const productImages=products.data.length
      ? await query(supabase.from('product_images').select('id,product_id,image_url,storage_path,alt_text,sort_order').in('product_id',products.data.map(p=>p.id)).order('sort_order').order('created_at'))
      : {data:[]};
    const variantCards=productId=>{
      const rows=variants.data.filter(v=>v.product_id===productId);
      return rows.map(v=>'<form class="variant-edit" data-variant="'+v.id+'"><div class="variant-fields">'+
        '<input class="field" id="vl'+v.id+'" aria-label="اسم النسخة" value="'+esc(v.label)+'" required maxlength="120">'+
        '<input class="field" id="vs'+v.id+'" aria-label="سعة التخزين GB" type="number" min="1" step="1" placeholder="التخزين GB" value="'+esc(v.storage_gb??"")+'">'+
        '<input class="field" id="vr'+v.id+'" aria-label="الذاكرة RAM GB" type="number" min="1" step="1" placeholder="RAM GB" value="'+esc(v.ram_gb??"")+'">'+
        '<input class="field" id="vc'+v.id+'" aria-label="اللون" placeholder="اللون" value="'+esc(v.color||"")+'">'+
        '<button class="btn ghost">حفظ النسخة</button></div></form>').join('');
    };
    target.innerHTML=shell('إضافة منتج إلى الكتالوج','المنتجات التي تنشئها الإدارة تعتمد مباشرة. أضف المتغيرات مثل اللون والذاكرة وسعة التخزين لتوحيد عروض التجار.',
      '<form id="adminProductForm" class="formgrid">'+field('اسم المنتج','apName','text','','required')+
      '<div><label class="label">القسم</label><select class="field" id="apCategory" required><option value="">اختر القسم</option>'+options(cats.data||[],'id','name_ar')+'</select></div>'+
      '<div class="full" id="apPhoneVariantWrap" hidden><h4>النسخة الأولى للهاتف (إلزامية)</h4><p class="muted">يجب تعريف نسخة واحدة على الأقل للهاتف قبل اعتماده، مثل 8GB / 256GB أو اللون المتوفر.</p><div class="formgrid">'+field('اسم النسخة','apVariantLabel','text','','maxlength="120"')+field('التخزين GB','apVariantStorage','number','','min="1" step="1"')+field('RAM GB','apVariantRam','number','','min="1" step="1"')+field('اللون','apVariantColor')+'</div></div>'+
      '<div><label class="label">العلامة التجارية</label><select class="field" id="apBrand"><option value="">بدون علامة</option>'+options(brands.data||[],'id','name')+'</select></div>'+
      field('الموديل','apModel')+field('رابط صورة المنتج (اختياري)','apImage','url')+
      '<div class="full"><label class="label" for="apImageFile">الصورة الرئيسية (JPG / PNG / WebP، حتى 5MB)</label><input class="field" id="apImageFile" type="file" accept="image/jpeg,image/png,image/webp"></div>'+
      '<div class="full"><label class="label" for="apGalleryFiles">صور إضافية للمعرض (يمكن اختيار عدة صور، كل صورة حتى 5MB)</label><input class="field" id="apGalleryFiles" type="file" accept="image/jpeg,image/png,image/webp" multiple></div>'+
      '<div class="full"><label class="label">الوصف</label><textarea class="field" id="apDescription" rows="2"></textarea></div>'+
      '<div class="full"><label class="label" for="apSpecs">المواصفات الفنية (كل سطر: الخاصية: القيمة)</label><textarea class="field" id="apSpecs" rows="5" placeholder="الشاشة: 6.7 بوصة AMOLED&#10;المعالج: Snapdragon 8 Gen 3&#10;البطارية: 5000 mAh"></textarea><small class="muted">أدخل المواصفات المتوفرة لديك فقط، ولا تضع قيماً تخمينية.</small></div>'+
      '<div class="full"><button class="btn">إضافة المنتج واعتماده</button><span id="apMessage"></span></div></form>');
    const rootFor=product=>{const c=(cats.data||[]).find(x=>String(x.id)===String(product.category_id));return c?.parent_id?(cats.data||[]).find(x=>String(x.id)===String(c.parent_id)):c;};
    const categorySelect=$('apCategory'),phoneVariantWrap=$('apPhoneVariantWrap'),variantLabelInput=$('apVariantLabel');
    const selectedRootCategory=()=>{const c=cats.data.find(x=>String(x.id)===String(categorySelect.value));return c?.parent_id?cats.data.find(x=>String(x.id)===String(c.parent_id)):c;};
    const updatePhoneVariantRequirement=()=>{const required=selectedRootCategory()?.slug==='phones';phoneVariantWrap.hidden=!required;variantLabelInput.required=required;};
    categorySelect.addEventListener('change',updatePhoneVariantRequirement);updatePhoneVariantRequirement();
    const phones=products.data.filter(p=>rootFor(p)?.slug==='phones');
    const accessories=products.data.filter(p=>rootFor(p)?.slug==='accessories');
    let relations=(compatibility.data||[]).slice().sort((a,b)=>{
      const phoneA=phones.find(p=>p.id===a.phone_id)?.name||'';
      const phoneB=phones.find(p=>p.id===b.phone_id)?.name||'';
      return phoneA.localeCompare(phoneB,'ar')||String(a.accessory_id).localeCompare(String(b.accessory_id));
    });
    const compatibilityRowMarkup=relation=>{
      const phone=phones.find(p=>p.id===relation.phone_id),accessory=accessories.find(p=>p.id===relation.accessory_id);
      const phoneName=phone?.name||'هاتف غير معروف',accessoryName=accessory?.name||'إكسسوار غير معروف';
      return '<tr data-compat-row data-search="'+esc([phoneName,phone?.model,accessoryName,accessory?.model].filter(Boolean).join(' ').toLocaleLowerCase())+'"><td><strong>'+esc(phoneName)+'</strong><div class="muted">'+esc(phone?.model||'—')+'</div></td><td><strong>'+esc(accessoryName)+'</strong><div class="muted">'+esc(accessory?.model||'—')+'</div></td><td><button type="button" class="btn danger remove-compatibility" data-phone="'+relation.phone_id+'" data-accessory="'+relation.accessory_id+'">إزالة الربط</button></td></tr>';
    };
    const renderCompatibilityTable=()=>{
      const body=target.querySelector('#compatibilityTableBody');
      const search=target.querySelector('#compatibilitySearch');
      const count=target.querySelector('#compatibilityCount');
      if(!body)return;
      const term=(search?.value||'').trim().toLocaleLowerCase();
      const filtered=relations.filter(relation=>{
        const phone=phones.find(p=>p.id===relation.phone_id),accessory=accessories.find(p=>p.id===relation.accessory_id);
        return !term||[phone?.name,phone?.model,accessory?.name,accessory?.model].filter(Boolean).join(' ').toLocaleLowerCase().includes(term);
      });
      body.innerHTML=filtered.length?filtered.map(compatibilityRowMarkup).join(''):'<tr><td colspan="3"><div class="empty">'+(relations.length?'لا توجد نتائج مطابقة للبحث.':'لا توجد علاقات توافق مسجلة بعد.')+'</div></td></tr>';
      if(count)count.textContent='عدد العلاقات: '+filtered.length+' من '+relations.length;
      body.querySelectorAll('.remove-compatibility').forEach(button=>button.addEventListener('click',async()=>{
        if(!confirm('هل تريد إزالة علاقة التوافق بين هذا الهاتف والإكسسوار؟'))return;
        button.disabled=true;
        const removed=await supabase.from('accessory_compatibility').delete().eq('phone_id',button.dataset.phone).eq('accessory_id',button.dataset.accessory);
        if(removed.error){alert(removed.error.message);button.disabled=false;return;}
        relations=relations.filter(item=>!(item.phone_id===button.dataset.phone&&item.accessory_id===button.dataset.accessory));
        renderCompatibilityTable();
      }));
    };
    target.insertAdjacentHTML('beforeend',shell('ربط الإكسسوارات بالأجهزة','اختر الهاتف والإكسسوار من القائمتين ثم اضغط «ربط». تظهر العلاقات الجديدة مباشرة في أعلى الجدول.',
      '<form id="compatibilityForm" class="formgrid"><div><label class="label" for="compatPhone">الهاتف</label><select class="field" id="compatPhone" required><option value="">اختر الهاتف</option>'+options(phones.map(p=>({...p,display_name:p.name+(p.model?' · '+p.model:'')})),'id','display_name')+'</select></div><div><label class="label" for="compatAccessory">الإكسسوار</label><select class="field" id="compatAccessory" required><option value="">اختر الإكسسوار</option>'+options(accessories.map(p=>({...p,display_name:p.name+(p.model?' · '+p.model:'')})),'id','display_name')+'</select></div><div class="full"><button class="btn" type="submit">ربط</button><span id="compatMessage" role="status" aria-live="polite"></span></div></form>'+
      '<div class="table-tools"><input class="field" id="compatibilitySearch" type="search" placeholder="ابحث باسم الهاتف أو الإكسسوار..." aria-label="البحث في علاقات التوافق"><span class="muted" id="compatibilityCount"></span></div>'+
      '<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>اسم الجهاز</th><th>اسم الإكسسوار المرتبط به</th><th>الإجراء</th></tr></thead><tbody id="compatibilityTableBody"></tbody></table></div>')); 
    renderCompatibilityTable();
    $('compatibilitySearch').addEventListener('input',renderCompatibilityTable);
    target.insertAdjacentHTML('beforeend',shell('المنتجات الحالية','ابحث في الكتالوج، غيّر الحالة، وافتح تفاصيل النسخ عند الحاجة.',
      tableToolsMarkup('adminProductsTools','ابحث باسم المنتج أو الموديل أو العلامة...')+
      (products.data.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المنتج</th><th>القسم والعلامة</th><th>المواصفات</th><th>المتغيرات</th><th>الحالة</th></tr></thead><tbody>'+products.data.map(p=>{
        const productVariantsRows=variants.data.filter(v=>v.product_id===p.id);
        const productImageRows=(productImages.data||[]).filter(x=>x.product_id===p.id);
        const productSpecs=p.specs&&typeof p.specs==='object'?p.specs:{};
        const specText=Object.entries(productSpecs).filter(([key])=>!['is_demo','demo_purpose'].includes(key)).map(([key,value])=>key+': '+(typeof value==='object'?JSON.stringify(value):String(value))).join('\n');
        const specCount=Object.keys(productSpecs).filter(key=>!['is_demo','demo_purpose'].includes(key)).length;
        const descriptionEditor='<details class="product-description-admin"><summary>'+(p.description?'الوصف التفصيلي · تعديل':'إضافة وصف تفصيلي')+'</summary><form class="product-description-edit" data-product="'+p.id+'"><textarea class="field" name="description" rows="4" maxlength="5000" placeholder="اكتب وصفاً واضحاً ومفصلاً للمنتج...">'+esc(p.description||'')+'</textarea><small class="muted">وصف المنتج الذي يظهر في صفحة التفاصيل. الحد الأقصى 5000 حرف.</small><button class="btn ghost" type="submit">حفظ الوصف</button><span class="muted" role="status"></span></form></details>';
        const specEditor='<details class="product-specs-admin"><summary>معلومات الكتالوج · '+specCount+' مواصفة · تعديل</summary><form class="product-specs-edit" data-product="'+p.id+'"><textarea class="field" name="specs" rows="5" maxlength="6000" placeholder="الشاشة: 6.7 بوصة AMOLED&#10;المعالج: Snapdragon 8 Gen 3">'+esc(specText)+'</textarea><small class="muted">سطر لكل معلومة بصيغة الخاصية: القيمة. احذف السطر لإزالة المعلومة.</small><button class="btn ghost" type="submit">حفظ معلومات الكتالوج</button><span class="muted" role="status"></span></form></details>';
        const productInfoEditor=descriptionEditor+specEditor;
        const coreEditor='<details class="product-core-admin"><summary>تحرير بيانات المنتج الأساسية</summary><form class="product-core-edit formgrid" data-product="'+p.id+'">'+
          '<div><label class="label">اسم المنتج</label><input class="field" name="name" required maxlength="180" value="'+esc(p.name)+'"></div>'+
          '<div><label class="label">الموديل</label><input class="field" name="model" maxlength="180" value="'+esc(p.model||'')+'"></div>'+
          '<div><label class="label">القسم</label><select class="field" name="category_id" required>'+options(cats.data||[],'id','name_ar',p.category_id)+'</select></div>'+
          '<div><label class="label">العلامة التجارية</label><select class="field" name="brand_id"><option value="">بدون علامة</option>'+options(brands.data||[],'id','name',p.brand_id)+'</select></div>'+
          '<div><label class="label">سنة الإصدار</label><input class="field" name="release_year" type="number" min="1970" max="2100" step="1" value="'+esc(p.release_year??'')+'"></div>'+
          '<div class="full"><label class="label">رابط الصورة الرئيسية</label><input class="field" name="image_url" type="url" maxlength="2000" value="'+esc(p.image_url||'')+'"></div>'+
          '<div class="full"><button class="btn ghost" type="submit">حفظ بيانات المنتج</button><span class="muted" role="status"></span></div></form></details>';
        const galleryAdmin='<details class="product-gallery-admin"><summary>'+productImageRows.length+' صور إضافية · إدارة المعرض</summary><div class="variant-list"><input class="field product-gallery-files" data-product="'+p.id+'" type="file" accept="image/jpeg,image/png,image/webp" multiple><button type="button" class="btn ghost upload-product-gallery" data-product="'+p.id+'">رفع الصور المختارة</button><div class="product-gallery-admin-list">'+(productImageRows.map(img=>'<div class="product-gallery-admin-item"><img src="'+esc(img.image_url)+'" alt="'+esc(img.alt_text||p.name)+'"><span>'+esc(img.alt_text||'صورة إضافية')+'</span><button type="button" class="btn danger remove-product-image" data-image="'+img.id+'" data-path="'+esc(img.storage_path||'')+'">حذف</button></div>').join('')||'<small class="muted">لا توجد صور إضافية بعد.</small>')+'</div></div></details>';
        return '<tr data-page-row data-search="'+esc([p.name,p.model,p.description,p.categories?.name_ar,p.brands?.name,Object.keys(productSpecs).join(' ')].filter(Boolean).join(' ').toLowerCase())+'"><td><strong>'+esc(p.name)+'</strong><div class="muted">'+esc(p.model||'—')+'</div>'+coreEditor+'</td><td>'+esc(p.categories?.name_ar||'—')+'<div class="muted">'+esc(p.brands?.name||'')+'</div></td><td>'+productInfoEditor+'</td><td><details><summary>'+productVariantsRows.length+' نسخة · إدارة النسخ</summary><div class="variant-list">'+(variantCards(p.id)||'<div class="muted">لا توجد متغيرات مسجلة.</div>')+'<form class="variant-new" data-product="'+p.id+'"><div class="variant-fields"><input class="field" name="label" aria-label="اسم النسخة الجديدة" placeholder="مثلاً: 8GB / 128GB" required maxlength="120"><input class="field" name="storage_gb" type="number" min="1" step="1" placeholder="التخزين GB"><input class="field" name="ram_gb" type="number" min="1" step="1" placeholder="RAM GB"><input class="field" name="color" placeholder="اللون"><button class="btn">إضافة متغير</button></div></form></div></details>'+galleryAdmin+'</td><td><select class="field product-status" data-product="'+p.id+'" style="min-width:115px"><option value="approved" '+(p.status==='approved'?'selected':'')+'>معتمد</option><option value="pending" '+(p.status==='pending'?'selected':'')+'>معلق</option><option value="rejected" '+(p.status==='rejected'?'selected':'')+'>مرفوض</option></select></td></tr>';
      }).join('')+'</tbody></table></div>':'<div class="empty">الكتالوج فارغ.</div>')));
    bindTableTools(target,'adminProductsTools');
    const parseSpecs=raw=>{
      const parsed={};
      const lines=String(raw||'').split(/\r?\n/);
      if(lines.length>30)throw new Error('الحد الأقصى 30 مواصفة للمنتج.');
      lines.forEach((line,index)=>{
        const value=line.trim();if(!value)return;
        const separator=value.indexOf(':');
        if(separator<1)throw new Error('السطر '+(index+1)+' يجب أن يكون بصيغة الخاصية: القيمة.');
        const key=value.slice(0,separator).trim(),specValue=value.slice(separator+1).trim();
        if(!key||!specValue)throw new Error('أكمل اسم المواصفة وقيمتها في السطر '+(index+1)+'.');
        if(key.length>60||specValue.length>240)throw new Error('اسم أو قيمة المواصفة أطول من الحد المسموح.');
        if(Object.prototype.hasOwnProperty.call(parsed,key))throw new Error('المواصفة «'+key+'» مكررة.');
        parsed[key]=specValue;
      });
      return parsed;
    };
    target.querySelectorAll('.product-core-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]'),message=form.querySelector('[role="status"]');
      const product=products.data.find(item=>item.id===form.dataset.product);
      if(!product){message.textContent='تعذر العثور على المنتج.';return;}
      const name=form.elements.name.value.trim(),model=form.elements.model.value.trim();
      const releaseYear=form.elements.release_year.value?Number(form.elements.release_year.value):null;
      const imageUrl=form.elements.image_url.value.trim()||null;
      const categoryId=Number(form.elements.category_id.value);
      const brandId=form.elements.brand_id.value?Number(form.elements.brand_id.value):null;
      if(!name||!Number.isInteger(categoryId)){message.textContent='أدخل اسم المنتج واختر القسم.';return;}
      if(releaseYear!==null&&(!Number.isInteger(releaseYear)||releaseYear<1970||releaseYear>2100)){message.textContent='سنة الإصدار غير صحيحة.';return;}
      const duplicate=products.data.find(item=>item.id!==product.id&&item.name.trim().toLocaleLowerCase()===name.toLocaleLowerCase()&&(item.model||'').trim().toLocaleLowerCase()===model.toLocaleLowerCase());
      if(duplicate){message.textContent='يوجد منتج آخر بالاسم والموديل نفسيهما.';return;}
      button.disabled=true;message.textContent='جارٍ حفظ بيانات المنتج…';
      const saved=await supabase.from('products').update({name,model:model||null,category_id:categoryId,brand_id:brandId,release_year:releaseYear,image_url:imageUrl}).eq('id',product.id);
      if(saved.error){message.textContent=saved.error.message;button.disabled=false;return;}
      product.name=name;product.model=model;product.category_id=categoryId;product.brand_id=brandId;product.release_year=releaseYear;product.image_url=imageUrl;
      message.textContent='تم حفظ بيانات المنتج.';button.disabled=false;
      renderTab('products','تم تحديث بيانات المنتج الأساسية.');
    }));
    target.querySelectorAll('.product-description-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]'),message=form.querySelector('[role="status"]');
      const product=products.data.find(item=>item.id===form.dataset.product);
      if(!product){message.textContent='تعذر العثور على المنتج.';return;}
      const description=form.elements.description.value.trim();
      if(description.length>5000){message.textContent='الوصف أطول من الحد المسموح.';return;}
      button.disabled=true;message.textContent='جارٍ حفظ الوصف…';
      const saved=await supabase.from('products').update({description:description||null}).eq('id',product.id);
      if(saved.error){message.textContent=saved.error.message;button.disabled=false;return;}
      product.description=description;
      form.querySelector('summary').textContent=description?'الوصف التفصيلي · تعديل':'إضافة وصف تفصيلي';
      message.textContent='تم حفظ الوصف التفصيلي.';button.disabled=false;
    }));
    target.querySelectorAll('.product-specs-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]'),message=form.querySelector('[role="status"]');
      const product=products.data.find(item=>item.id===form.dataset.product);
      if(!product){message.textContent='تعذر العثور على المنتج.';return;}
      let parsed;
      try{parsed=parseSpecs(form.elements.specs.value);}catch(error){message.textContent=error.message;return;}
      const metadata=Object.fromEntries(Object.entries(product.specs||{}).filter(([key])=>['is_demo','demo_purpose'].includes(key)));
      button.disabled=true;message.textContent='جارٍ حفظ المواصفات…';
      const saved=await supabase.from('products').update({specs:{...metadata,...parsed}}).eq('id',product.id);
      if(saved.error){message.textContent=saved.error.message;button.disabled=false;return;}
      product.specs={...metadata,...parsed};
      form.querySelector('summary').textContent=Object.keys(parsed).length+' مواصفة · تعديل';
      message.textContent='تم حفظ المواصفات.';button.disabled=false;
    }));
    const optimizeProductImage=async file=>{
      if(!['image/jpeg','image/png','image/webp'].includes(file.type))throw new Error('الصورة يجب أن تكون JPG أو PNG أو WebP.');
      if(file.size>20*1024*1024)throw new Error('حجم الصورة الأصلية يتجاوز 20MB.');
      try{
        if(typeof createImageBitmap!=='function')throw new Error('image optimization unavailable');
        const bitmap=await createImageBitmap(file);
        const scale=Math.min(1,1800/Math.max(bitmap.width,bitmap.height));
        const canvas=document.createElement('canvas');
        canvas.width=Math.max(1,Math.round(bitmap.width*scale));
        canvas.height=Math.max(1,Math.round(bitmap.height*scale));
        const context=canvas.getContext('2d');
        if(!context){bitmap.close?.();throw new Error('تعذر تجهيز الصورة.');}
        context.drawImage(bitmap,0,0,canvas.width,canvas.height);
        bitmap.close?.();
        const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/webp',0.82));
        if(!blob)throw new Error('تعذر ضغط الصورة.');
        if(blob.size>4*1024*1024)throw new Error('حجم الصورة بعد الضغط ما زال أكبر من 4MB.');
        return {blob,type:'image/webp',ext:'webp'};
      }catch(error){
        if(file.size<=4*1024*1024)return {blob:file,type:file.type,ext:file.type==='image/png'?'png':file.type==='image/webp'?'webp':'jpg'};
        throw new Error(error.message==='image optimization unavailable'?'المتصفح لا يدعم ضغط الصور؛ استخدم صورة لا يتجاوز حجمها 4MB.':(error.message||'تعذر ضغط الصورة.'));
      }
    };
    const uploadGallery=async(productId,files)=>{
      const valid=[...files];
      if(!valid.length)throw new Error('اختر صورة واحدة على الأقل.');
      if(valid.some(file=>file.size>20*1024*1024||!['image/jpeg','image/png','image/webp'].includes(file.type)))throw new Error('كل الصور يجب أن تكون JPG أو PNG أو WebP وألا يتجاوز حجم الصورة الأصلية 20MB.');
      const rows=[],paths=[];
      for(const file of valid){
        const optimized=await optimizeProductImage(file);
        const path='products/'+productId+'/'+crypto.randomUUID()+'.'+optimized.ext;
        const uploaded=await supabase.storage.from('product-images').upload(path,optimized.blob,{contentType:optimized.type,upsert:false});
        if(uploaded.error){if(paths.length)await supabase.storage.from('product-images').remove(paths);throw uploaded.error;}
        paths.push(path);
        rows.push({product_id:productId,storage_path:path,image_url:supabase.storage.from('product-images').getPublicUrl(path).data.publicUrl,alt_text:file.name.replace(/\\.[^.]+$/,'').slice(0,160),sort_order:(productImages.data||[]).filter(x=>x.product_id===productId).length+rows.length+1});
      }
      const saved=await supabase.from('product_images').insert(rows);
      if(saved.error){await supabase.storage.from('product-images').remove(paths);throw saved.error;}
    };
    target.querySelectorAll('.upload-product-gallery').forEach(button=>button.addEventListener('click',async()=>{
      const id=button.dataset.product,input=target.querySelector('.product-gallery-files[data-product="'+id+'"]');
      button.disabled=true;button.textContent='جارٍ الرفع…';
      try{await uploadGallery(id,input.files);renderTab('products','تم تحديث معرض صور المنتج.');}
      catch(error){alert(error.message||'تعذر رفع الصور.');button.disabled=false;button.textContent='رفع الصور المختارة';}
    }));
    target.querySelectorAll('.remove-product-image').forEach(button=>button.addEventListener('click',async()=>{
      if(!confirm('حذف هذه الصورة من معرض المنتج؟'))return;
      button.disabled=true;
      const removed=await supabase.from('product_images').delete().eq('id',button.dataset.image);
      if(removed.error){alert(removed.error.message);button.disabled=false;return;}
      if(button.dataset.path)await supabase.storage.from('product-images').remove([button.dataset.path]);
      renderTab('products','تم حذف الصورة من المعرض.');
    }));
    $('adminProductForm').addEventListener('submit',async event=>{
      event.preventDefault();const button=event.submitter;button.disabled=true;
      const name=$('apName').value.trim(),model=$('apModel').value.trim(),file=$('apImageFile').files[0],galleryFiles=$('apGalleryFiles').files;
      let productSpecs;
      try{productSpecs=parseSpecs($('apSpecs').value);}catch(error){$('apMessage').innerHTML=note(error.message,'error');button.disabled=false;return;}
      const isPhone=selectedRootCategory()?.slug==='phones';
      const variantLabel=$('apVariantLabel').value.trim();
      if(isPhone&&!variantLabel){$('apMessage').innerHTML=note('لا يمكن اعتماد هاتف دون إضافة نسخة واحدة على الأقل وكتابة اسمها.','error');$('apVariantLabel').focus();button.disabled=false;return;}
      const variantStorage=$('apVariantStorage').value?Number($('apVariantStorage').value):null;
      const variantRam=$('apVariantRam').value?Number($('apVariantRam').value):null;
      if((variantStorage!==null&&(!Number.isInteger(variantStorage)||variantStorage<=0))||(variantRam!==null&&(!Number.isInteger(variantRam)||variantRam<=0))){$('apMessage').innerHTML=note('أدخل سعة تخزين وRAM كأعداد صحيحة موجبة.','error');button.disabled=false;return;}
      const duplicate=await supabase.from('products').select('id,name,model').ilike('name',name).limit(100);
      if(duplicate.error){$('apMessage').innerHTML=note(duplicate.error.message,'error');button.disabled=false;return;}
      const normalized=x=>String(x||'').trim().toLocaleLowerCase();
      const existing=(duplicate.data||[]).find(x=>normalized(x.name)===normalized(name)&&normalized(x.model)===normalized(model));
      if(existing){$('apMessage').innerHTML=note('هذا المنتج موجود مسبقاً في الكتالوج. افتح المنتج الحالي وأضف النسخة الجديدة بدلاً من إنشاء منتج مكرر.','error');button.disabled=false;return;}
      if(file&&(file.size>20*1024*1024||!['image/jpeg','image/png','image/webp'].includes(file.type))){$('apMessage').innerHTML=note('الصورة يجب أن تكون JPG أو PNG أو WebP وألا يتجاوز حجمها الأصلي 20MB.','error');button.disabled=false;return;}
      if([...galleryFiles].some(f=>f.size>20*1024*1024||!['image/jpeg','image/png','image/webp'].includes(f.type))){$('apMessage').innerHTML=note('صور المعرض يجب أن تكون JPG أو PNG أو WebP وألا يتجاوز حجم كل صورة أصلية 20MB.','error');button.disabled=false;return;}
      let imageUrl=$('apImage').value.trim()||null,uploadedPath=null;
      if(file){
        const optimized=await optimizeProductImage(file);
        uploadedPath=crypto.randomUUID()+'.'+optimized.ext;
        const uploaded=await supabase.storage.from('product-images').upload(uploadedPath,optimized.blob,{contentType:optimized.type,upsert:false});
        if(uploaded.error){$('apMessage').innerHTML=note('تعذر رفع الصورة: '+uploaded.error.message,'error');button.disabled=false;return;}
        imageUrl=supabase.storage.from('product-images').getPublicUrl(uploadedPath).data.publicUrl;
      }
      const result=await supabase.from('products').insert({name,category_id:Number($('apCategory').value),brand_id:$('apBrand').value?Number($('apBrand').value):null,model:model||null,image_url:imageUrl,description:$('apDescription').value.trim()||null,specs:productSpecs,status:'approved',created_by:session().user.id}).select('id').single();
      if(result.error&&uploadedPath)await supabase.storage.from('product-images').remove([uploadedPath]);
      if(!result.error&&isPhone){
        const variantSaved=await supabase.from('product_variants').insert({product_id:result.data.id,label:variantLabel,storage_gb:variantStorage,ram_gb:variantRam,color:$('apVariantColor').value.trim()||null});
        if(variantSaved.error){
          await supabase.from('products').delete().eq('id',result.data.id);
          if(uploadedPath)await supabase.storage.from('product-images').remove([uploadedPath]);
          $('apMessage').innerHTML=note('تعذر حفظ النسخة الأولى؛ لم يتم اعتماد المنتج. '+variantSaved.error.message,'error');button.disabled=false;return;
        }
      }
      if(!result.error&&galleryFiles.length){try{await uploadGallery(result.data.id,galleryFiles);}catch(error){$('apMessage').innerHTML=note('تم إنشاء المنتج، لكن تعذر رفع بعض صور المعرض: '+error.message,'error');button.disabled=false;renderTab('products','تم إنشاء المنتج مع ملاحظة حول الصور.');return;}}
      $('apMessage').innerHTML=note(result.error?.message||'تمت إضافة المنتج إلى الكتالوج ومعرض صوره.',''+(result.error?'error':'ok'));button.disabled=false;
      if(!result.error)renderTab('products','تم حفظ التغييرات على الكتالوج والتوافق.');
    });
    $('compatibilityForm').addEventListener('submit',async event=>{
      event.preventDefault();
      const button=event.submitter,phoneId=$('compatPhone').value,accessoryId=$('compatAccessory').value;
      if(!phoneId||!accessoryId)return;
      if(relations.some(item=>item.phone_id===phoneId&&item.accessory_id===accessoryId)){
        $('compatMessage').innerHTML=note('هذا الربط موجود مسبقاً ولا حاجة لإضافته مرة أخرى.','error');
        return;
      }
      button.disabled=true;
      const saved=await supabase.from('accessory_compatibility').upsert({phone_id:phoneId,accessory_id:accessoryId},{onConflict:'accessory_id,phone_id',ignoreDuplicates:true});
      if(saved.error){
        $('compatMessage').innerHTML=note(saved.error.message,'error');
        button.disabled=false;
        return;
      }
      relations.unshift({phone_id:phoneId,accessory_id:accessoryId});
      renderCompatibilityTable();
      $('compatibilityForm').reset();
      $('compatMessage').innerHTML=note('تم ربط الهاتف بالإكسسوار وإضافة العلاقة في أعلى الجدول.','ok');
      button.disabled=false;
    });
    target.querySelectorAll('.product-status').forEach(select=>select.addEventListener('change',async()=>{
      select.disabled=true;
      const result=await supabase.from('products').update({status:select.value}).eq('id',select.dataset.product);
      if(result.error){alert(result.error.message);select.disabled=false;}else renderTab('products','تم حفظ التغييرات على الكتالوج والتوافق.');
    }));
    target.querySelectorAll('.variant-new').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const button=form.querySelector('button');button.disabled=true;
      const value=name=>form.elements[name].value.trim();
      const result=await supabase.from('product_variants').insert({
        product_id:form.dataset.product,label:value('label'),
        storage_gb:value('storage_gb')?Number(value('storage_gb')):null,
        ram_gb:value('ram_gb')?Number(value('ram_gb')):null,
        color:value('color')||null
      });
      if(result.error){alert(result.error.message);button.disabled=false;}else renderTab('products','تم حفظ التغييرات على الكتالوج والتوافق.');
    }));
    target.querySelectorAll('.variant-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const id=form.dataset.variant;const button=form.querySelector('button');button.disabled=true;
      const result=await supabase.from('product_variants').update({
        label:$('vl'+id).value.trim(),
        storage_gb:$('vs'+id).value?Number($('vs'+id).value):null,
        ram_gb:$('vr'+id).value?Number($('vr'+id).value):null,
        color:$('vc'+id).value.trim()||null
      }).eq('id',id);
      if(result.error){alert(result.error.message);button.disabled=false;}else renderTab('products','تم حفظ التغييرات على الكتالوج والتوافق.');
    }));
  }


  async function adminHomepageFeatures(target) {
    const [productsResult, highlightsResult] = await Promise.all([
      query(supabase.from('products').select('id,name,model,categories(name_ar),brands(name)').eq('status','approved').order('name').limit(500)),
      query(supabase.from('homepage_product_highlights').select('product_id,is_featured,is_offer,is_active,featured_order,offer_order,featured_badge,offer_badge,starts_at,ends_at'))
    ]);
    const toLocalDateTime = value => {
      if (!value) return '';
      const date = new Date(value);
      return Number.isNaN(date.getTime()) ? '' : new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0,16);
    };
    const saved = new Map((highlightsResult.data || []).map(row => [String(row.product_id), row]));
    const rows = productsResult.data || [];
    const markup = rows.map(product => {
      const item = saved.get(String(product.id)) || {};
      const search = [product.name, product.model, product.brands?.name, product.categories?.name_ar].filter(Boolean).join(' ');
      return '<tr data-page-row data-search="'+esc(search.toLocaleLowerCase())+'" data-home-product="'+product.id+'">'+
        '<td><strong>'+esc(product.name)+'</strong><div class="muted">'+esc([product.brands?.name,product.model,product.categories?.name_ar].filter(Boolean).join(' · ')||'')+'</div></td>'+
        '<td><label><input type="checkbox" data-home-featured '+(item.is_featured?'checked':'')+'> بارز</label><div><input class="field" type="number" min="0" step="1" data-home-feature-order value="'+esc(item.featured_order??100)+'" aria-label="ترتيب المنتج البارز"></div></td>'+
        '<td><label><input type="checkbox" data-home-offer '+(item.is_offer?'checked':'')+'> ضمن العروض</label><div><input class="field" type="number" min="0" step="1" data-home-offer-order value="'+esc(item.offer_order??100)+'" aria-label="ترتيب العرض"></div></td>'+
        '<td><input class="field" maxlength="40" data-home-featured-badge value="'+esc(item.featured_badge||'رائج')+'" aria-label="شارة المنتج البارز"></td>'+
        '<td><input class="field" maxlength="40" data-home-offer-badge value="'+esc(item.offer_badge||'عرض من المتاجر')+'" aria-label="شارة العرض"></td>'+
        '<td><label class="label">يبدأ في</label><input class="field" type="datetime-local" data-home-start value="'+toLocalDateTime(item.starts_at)+'"><label class="label">ينتهي في</label><input class="field" type="datetime-local" data-home-end value="'+toLocalDateTime(item.ends_at)+'"></td>'+
        '<td><label><input type="checkbox" data-home-active '+(item.is_active!==false?'checked':'')+'> مفعّل</label></td>'+
        '<td><button type="button" class="btn" data-save-home-product>حفظ</button><div class="muted" data-home-save-status role="status"></div></td></tr>';
    }).join('');
    target.innerHTML = shell('مختارات الصفحة الرئيسية','اختر المنتجات التي تظهر في «منتجات بارزة» أو «عروض المتاجر». حدد وقت بداية ونهاية اختياريين؛ اتركهما فارغين ليبقى المنتج دون مدة. تنتهي الإتاحة تلقائياً بعد وقت النهاية.',
      note('يمكن وضع المنتج في القسمين معاً. الرقم الأصغر يعني ظهوراً أعلى. أوقات الجدولة حسب المنطقة الزمنية لجهازك. اترك تاريخ البداية أو النهاية فارغاً إذا لم تكن تحتاجه.','')+
      tableToolsMarkup('homepageHighlightsTools','ابحث باسم المنتج أو الموديل أو العلامة...')+
      (markup?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المنتج</th><th>المنتجات البارزة</th><th>عروض المتاجر</th><th>شارة المنتج البارز</th><th>شارة العرض</th><th>مدة الظهور</th><th>الظهور</th><th>حفظ</th></tr></thead><tbody>'+markup+'</tbody></table></div>':'<div class="empty">لا توجد منتجات معتمدة في الكتالوج.</div>'));
    bindTableTools(target,'homepageHighlightsTools');
    target.querySelectorAll('[data-save-home-product]').forEach(button=>button.addEventListener('click',async()=>{
      const row=button.closest('[data-home-product]');
      const status=row.querySelector('[data-home-save-status]');
      const payload={
        product_id:row.dataset.homeProduct,
        is_featured:row.querySelector('[data-home-featured]').checked,
        featured_order:Math.max(0,Number(row.querySelector('[data-home-feature-order]').value)||0),
        is_offer:row.querySelector('[data-home-offer]').checked,
        offer_order:Math.max(0,Number(row.querySelector('[data-home-offer-order]').value)||0),
        featured_badge:row.querySelector('[data-home-featured-badge]').value.trim()||'رائج',
        offer_badge:row.querySelector('[data-home-offer-badge]').value.trim()||'عرض من المتاجر',
        starts_at:row.querySelector('[data-home-start]').value ? new Date(row.querySelector('[data-home-start]').value).toISOString() : null,
        ends_at:row.querySelector('[data-home-end]').value ? new Date(row.querySelector('[data-home-end]').value).toISOString() : null,
        is_active:row.querySelector('[data-home-active]').checked,
        updated_at:new Date().toISOString()
      };
      const startValue=row.querySelector('[data-home-start]').value;
      const endValue=row.querySelector('[data-home-end]').value;
      if(startValue&&endValue&&new Date(endValue)<=new Date(startValue)){
        status.textContent='وقت النهاية يجب أن يكون بعد وقت البداية.';
        status.style.color='#a33131';
        return;
      }
      button.disabled=true;status.textContent='جارٍ الحفظ…';
      const result=await supabase.from('homepage_product_highlights').upsert(payload,{onConflict:'product_id'});
      if(result.error){status.textContent='تعذر الحفظ: '+result.error.message;status.style.color='#a33131';}
      else{status.textContent='تم الحفظ';status.style.color='#126846';}
      button.disabled=false;
    }));
  }

  async function adminPaymentSettings(target) {
    const result=await query(supabase.from('subscription_payment_settings').select('*').eq('id',1).single());
    const s=result.data;
    if(!primaryAdmin){
      const yesNo=value=>value?'مفعّل':'معطّل';
      target.innerHTML=shell('إعدادات الاشتراكات والدفع','صلاحية عرض فقط؛ تعديل وسائل الدفع وأسعار الاشتراكات متاح للمالك الأساسي حصراً.',
        '<div class="table-scroll"><table class="admin-data-table"><tbody>'+
        '<tr><th colspan="2">شام كاش</th></tr>'+
        '<tr><td>حالة الوسيلة</td><td>'+yesNo(s.shamcash_enabled)+'</td></tr>'+
        '<tr><td>رقم المحفظة</td><td>'+esc(s.shamcash_wallet_number||'—')+'</td></tr>'+
        '<tr><td>اسم صاحب المحفظة</td><td>'+esc(s.shamcash_account_name||'—')+'</td></tr>'+
        '<tr><td>الاشتراك الشهري</td><td>'+esc(s.monthly_price_syp??'—')+' ل.س</td></tr>'+
        '<tr><td>الاشتراك السنوي</td><td>'+esc(s.yearly_price_syp??'—')+' ل.س</td></tr>'+
        '<tr><th colspan="2">واتساب</th></tr>'+
        '<tr><td>حالة الوسيلة</td><td>'+yesNo(s.whatsapp_enabled)+'</td></tr>'+
        '<tr><td>رقم واتساب الإدارة</td><td>'+esc(s.whatsapp_number||'—')+'</td></tr>'+
        '<tr><th colspan="2">تعليمات الدفع</th></tr>'+
        '<tr><td colspan="2">'+esc(s.transfer_instructions||'—')+'</td></tr>'+
        '</tbody></table></div>')+
        note('يمكنك الاطلاع على الإعدادات الحالية فقط. لا تملك صلاحية تعديلها.','');
      return;
    }
    target.innerHTML=shell('إعدادات الاشتراكات والدفع','تظهر هذه البيانات للتجار فقط. لا تفعّل وسيلة دفع قبل إدخال بياناتها وأسعارها الصحيحة.',
      '<form id="paymentSettingsForm" class="formgrid">'+
      '<div class="full"><h4>شام كاش</h4><label><input id="psShamEnabled" type="checkbox" '+(s.shamcash_enabled?'checked':'')+'> تفعيل الدفع عبر شام كاش</label></div>'+
      field('رقم محفظة شام كاش','psWallet','text',s.shamcash_wallet_number||'')+
      field('اسم صاحب المحفظة','psWalletName','text',s.shamcash_account_name||'')+
      field('سعر الاشتراك الشهري بالليرة السورية','psMonthly','number',s.monthly_price_syp||'','min="0.01" step="0.01"')+
      field('سعر الاشتراك السنوي بالليرة السورية','psYearly','number',s.yearly_price_syp||'','min="0.01" step="0.01"')+
      '<div class="full"><h4>التواصل عبر واتساب</h4><label><input id="psWhatsappEnabled" type="checkbox" '+(s.whatsapp_enabled?'checked':'')+'> تفعيل طلب الاشتراك عبر واتساب</label></div>'+
      field('رقم واتساب الإدارة مع مفتاح الدولة','psWhatsapp','tel',s.whatsapp_number||'')+
      '<div class="full"><label class="label" for="psInstructions">تعليمات التحويل أو الدفع</label><textarea class="field" id="psInstructions" rows="3">'+esc(s.transfer_instructions||'')+'</textarea></div>'+
      '<div class="full"><button class="btn" type="submit">حفظ إعدادات الدفع</button><span id="psMessage" role="status" aria-live="polite"></span></div></form>')+
      note('الأسعار الحالية تحفظ بالليرة السورية. اترك وسيلة الدفع معطلة حتى تتأكد من رقم المحفظة والأسعار.','');
    $('paymentSettingsForm').addEventListener('submit',async event=>{
      event.preventDefault();
      const button=event.submitter,message=$('psMessage');
      const shamEnabled=$('psShamEnabled').checked,whatsappEnabled=$('psWhatsappEnabled').checked;
      const wallet=$('psWallet').value.trim(),whatsapp=$('psWhatsapp').value.trim();
      const monthly=$('psMonthly').value?Number($('psMonthly').value):null,yearly=$('psYearly').value?Number($('psYearly').value):null;
      if(shamEnabled&&(!wallet||!(monthly>0)||!(yearly>0))){message.innerHTML=note('لتفعيل شام كاش أدخل رقم المحفظة وسعراً موجباً للاشتراك الشهري والسنوي.','error');return;}
      if(whatsappEnabled&&!whatsapp){message.innerHTML=note('أدخل رقم واتساب الإدارة قبل تفعيل هذه الوسيلة.','error');return;}
      button.disabled=true;
      const saved=await supabase.from('subscription_payment_settings').update({
        shamcash_enabled:shamEnabled,shamcash_wallet_number:wallet||null,shamcash_account_name:$('psWalletName').value.trim()||null,
        whatsapp_enabled:whatsappEnabled,whatsapp_number:whatsapp||null,transfer_instructions:$('psInstructions').value.trim()||null,
        monthly_price_syp:monthly,yearly_price_syp:yearly,updated_by:session().user.id,updated_at:new Date().toISOString()
      }).eq('id',1).select('id').single();
      message.innerHTML=note(saved.error?.message||'تم حفظ إعدادات الاشتراكات والدفع.',''+(saved.error?'error':'ok'));
      button.disabled=false;
    });
  }

  async function adminPaymentRequests(target) {
    const [requestsResult,shopsResult,merchantsResult]=await Promise.all([
      query(supabase.from('subscription_payment_requests').select('*').order('created_at',{ascending:false}).limit(300)),
      query(supabase.from('shops').select('id,name,owner_id')),
      query(supabase.rpc('admin_list_merchants'))
    ]);
    const requests=requestsResult.data||[],shops=shopsResult.data||[],merchants=merchantsResult.data||[];
    const shopById=new Map(shops.map(x=>[x.id,x])),merchantById=new Map(merchants.map(x=>[x.user_id,x]));
    const statusLabel=status=>({pending_review:'بانتظار مراجعة التحويل',pending_contact:'بانتظار التواصل والتحقق',approved:'مفعّل',rejected:'مرفوض'}[status]||status);
    const pending=requests.filter(x=>['pending_review','pending_contact'].includes(x.status));
    const rows=requests.map(req=>{
      const shop=shopById.get(req.root_shop_id),merchant=merchantById.get(req.owner_id);
      const method=req.payment_method==='shamcash'?'شام كاش':'واتساب';
      const details=req.payment_method==='shamcash'
        ? '<div class="muted">رقم العملية: <strong>'+esc(req.transaction_reference||'—')+'</strong></div><div class="muted">المحفظة: '+esc(req.wallet_number_snapshot||'—')+' · '+esc(req.wallet_name_snapshot||'')+'</div>'
        : '<div class="muted">واتساب: '+esc(req.whatsapp_number_snapshot||'—')+'</div>';
      const waDigits=String(req.whatsapp_number_snapshot||'').replace(/[^0-9]/g,'');
      const waLink=waDigits?'https://wa.me/'+waDigits+'?text='+encodeURIComponent('متابعة طلب اشتراك جوال سوريا '+req.id):'';
      const actions=['pending_review','pending_contact'].includes(req.status)
        ? '<button type="button" class="btn" data-review-payment="'+req.id+'" data-action="approve">تأكيد الدفع</button><button type="button" class="btn danger" data-review-payment="'+req.id+'" data-action="reject">رفض</button>'+(req.payment_method==='whatsapp'&&waLink?'<a class="btn ghost" href="'+waLink+'" target="_blank" rel="noopener">واتساب</a>':'')
        : '—';
      return '<tr data-page-row data-search="'+esc([shop?.name,merchant?.display_name,merchant?.phone,req.plan_code,req.payment_method,req.status,req.transaction_reference].filter(Boolean).join(' ').toLowerCase())+'"><td><strong>'+esc(shop?.name||'متجر غير معروف')+'</strong><div class="muted">'+esc(merchant?.display_name||'حساب غير معروف')+' · '+esc(merchant?.phone||'')+'</div></td><td>'+(req.plan_code==='monthly'?'شهري':'سنوي')+'<div class="muted">'+method+' · '+(req.amount_syp?Number(req.amount_syp).toLocaleString('ar-SY')+' ل.س':'السعر يحدد بالتواصل')+'</div>'+details+'</td><td>'+dateText(req.created_at)+'</td><td><span class="tag">'+statusLabel(req.status)+'</span>'+(req.admin_note?'<div class="muted">'+esc(req.admin_note)+'</div>':'')+'</td><td><div class="review-controls">'+actions+'</div></td></tr>';
    }).join('');
    target.innerHTML=shell('طلبات الاشتراك والدفع','لا تضغط «تأكيد الدفع» إلا بعد التحقق من وصول الحوالة أو استلام المبلغ المتفق عليه.',
      stats([stat(requests.length,'كل الطلبات'),stat(pending.length,'طلبات تحتاج مراجعة'),stat(requests.filter(x=>x.status==='approved').length,'طلبات مفعّلة')])+
      tableToolsMarkup('paymentRequestsTools','ابحث باسم المتجر أو التاجر أو رقم العملية...')+
      (rows?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>المتجر والتاجر</th><th>الخطة وطريقة الدفع</th><th>التاريخ</th><th>الحالة</th><th>الإجراء</th></tr></thead><tbody>'+rows+'</tbody></table></div>':'<div class="empty">لا توجد طلبات اشتراك.</div>'));
    bindTableTools(target,'paymentRequestsTools');
    target.querySelectorAll('[data-review-payment]').forEach(button=>button.addEventListener('click',async()=>{
      const id=button.dataset.reviewPayment,action=button.dataset.action;
      if(action==='approve'&&!confirm('هل تحققت بنفسك من وصول المبلغ؟ سيُفعّل الاشتراك فور التأكيد.'))return;
      const adminNote=prompt(action==='reject'?'سبب رفض الطلب (اختياري):':'ملاحظة إدارية (اختيارية):');
      if(adminNote===null)return;
      let result;
      button.disabled=true;
      if(action==='approve'){
        const amountInput=prompt('أدخل المبلغ الذي استلمته فعلياً بالليرة السورية. لن يُسجل الدفع دون مبلغ موجب.', '');
        if(amountInput===null){button.disabled=false;return;}
        const receivedAmount=Number(amountInput.replace(/,/g,'').trim());
        if(!Number.isFinite(receivedAmount)||receivedAmount<=0){alert('أدخل مبلغاً صحيحاً أكبر من صفر.');button.disabled=false;return;}
        result=await supabase.rpc('admin_confirm_subscription_payment',{p_request_id:id,p_received_amount_syp:receivedAmount,p_admin_note:adminNote.trim()||null});
      }else{
        result=await supabase.rpc('admin_review_subscription_payment_request',{p_request_id:id,p_action:'reject',p_admin_note:adminNote.trim()||null});
      }
      if(result.error){alert(result.error.message);button.disabled=false;return;}
      alert(action==='approve'?'تم التحقق وتفعيل الاشتراك.':'تم رفض طلب الاشتراك.');
      await renderTab('payments','تم تحديث طلب الاشتراك.');
    }));
  }
  async function adminShops(target) {
    const [shopsResult,merchantsResult,governoratesResult,requestsResult,subscriptionsResult]=await Promise.all([
      query(supabase.from('shops').select('id,name,description,address,city,area,governorate_id,status,is_verified,is_demo,owner_id,parent_shop_id,root_shop_id,created_at,governorates(name_ar)').order('created_at',{ascending:false}).limit(500)),
      query(supabase.rpc('admin_list_merchants')),
      query(supabase.from('governorates').select('id,name_ar').order('name_ar')),
      query(supabase.from('shop_branch_requests').select('id,root_shop_id,owner_id,governorate_id,city,area,address,description,phone,whatsapp,status,admin_note,created_at').eq('status','pending').order('created_at',{ascending:true}).limit(200)),
      query(supabase.from('shop_subscriptions').select('id,root_shop_id,owner_id,plan_code,status,starts_at,ends_at,is_current,admin_note,created_at,updated_at').order('created_at',{ascending:false}).limit(500))
    ]);
    const shops=shopsResult.data||[];
    const merchants=merchantsResult.data||[];
    const branchRequests=requestsResult.data||[];
    const subscriptions=subscriptionsResult.data||[];
    const shopById=new Map(shops.map(shop=>[shop.id,shop]));
    const merchantById=new Map(merchants.map(merchant=>[merchant.user_id,merchant]));
    const currentSubscription=rootId=>subscriptions.find(item=>item.root_shop_id===rootId&&item.is_current)||null;
    const subscriptionIsActive=sub=>!!sub&&['trialing','active'].includes(sub.status)&&new Date(sub.ends_at).getTime()>Date.now();
    const shopIds=shops.map(shop=>shop.id);
    const [offersResult,contactsResult]=shopIds.length?await Promise.all([
      query(supabase.from('shop_products').select('shop_id,is_active').in('shop_id',shopIds)),
      query(supabase.from('shop_contacts').select('shop_id,type,value,is_primary').in('shop_id',shopIds))
    ]):[{data:[]},{data:[]}];
    const offers=offersResult.data||[];
    const contacts=contactsResult.data||[];
    const offerCounts=new Map(),activeOfferCounts=new Map(),contactMap=new Map();
    offers.forEach(item=>{
      offerCounts.set(item.shop_id,(offerCounts.get(item.shop_id)||0)+1);
      if(item.is_active)activeOfferCounts.set(item.shop_id,(activeOfferCounts.get(item.shop_id)||0)+1);
    });
    contacts.forEach(item=>{
      const list=contactMap.get(item.shop_id)||[];
      list.push(item);contactMap.set(item.shop_id,list);
    });
    const shopCountByOwner=new Map();
    shops.forEach(shop=>shopCountByOwner.set(shop.owner_id,(shopCountByOwner.get(shop.owner_id)||0)+1));
    const activeCount=shops.filter(x=>x.status==='active'&&!x.is_demo).length;
    const suspendedCount=shops.filter(x=>x.status==='suspended'&&!x.is_demo).length;
    const verifiedCount=shops.filter(x=>x.is_verified&&!x.is_demo).length;
    const rootCount=shops.filter(x=>!x.parent_shop_id&&!x.is_demo).length;
    const branchCount=shops.filter(x=>!!x.parent_shop_id&&!x.is_demo).length;
    const base=location.pathname.startsWith('/Jawal')?'/Jawal':'';
    const contactSummary=shopId=>(contactMap.get(shopId)||[]).map(item=>
      '<span class="tag">'+(item.type==='whatsapp'?'واتساب':item.type==='phone'?'هاتف':esc(item.type))+': '+esc(item.value)+'</span>'
    ).join(' ');
    const subscriptionSummary=shop=>{
      if(shop.parent_shop_id)return '<span class="tag">مشمول باشتراك المتجر الرئيسي</span>';
      if(shop.is_demo)return '<span class="tag">بيانات تجريبية</span>';
      const sub=currentSubscription(shop.id);
      if(!sub)return '<span class="tag">لا يوجد اشتراك</span>';
      const active=subscriptionIsActive(sub);
      const label=sub.plan_code==='trial'?'تجربة مجانية':sub.plan_code==='monthly'?'شهري':'سنوي';
      return '<span class="tag">'+(active?label+' ساري':label+' منتهٍ / غير نشط')+' · حتى '+dateText(sub.ends_at)+'</span>';
    };
    const merchantShopCards=merchant=>{
      const ownShops=shops.filter(shop=>shop.owner_id===merchant.user_id);
      return ownShops.length?ownShops.map(shop=>{
        const gov=shop.governorates?.name_ar||governoratesResult.data.find(g=>String(g.id)===String(shop.governorate_id))?.name_ar||'محافظة غير محددة';
        const parent=shop.parent_shop_id?shopById.get(shop.parent_shop_id):null;
        const isRoot=!shop.parent_shop_id;
        const shopSubscriptionHistory=isRoot&&!shop.is_demo?subscriptions.filter(item=>item.root_shop_id===shop.id).sort((a,b)=>new Date(b.created_at)-new Date(a.created_at)):[];
        const subscriptionHistoryMarkup=isRoot&&!shop.is_demo?'<details class="admin-subscription-history"><summary>سجل الاشتراكات ('+shopSubscriptionHistory.length+')</summary><div class="variant-list">'+(shopSubscriptionHistory.length?shopSubscriptionHistory.map(item=>{
          const plan=item.plan_code==='trial'?'تجريبي':item.plan_code==='monthly'?'شهري':'سنوي';
          const status=item.status==='active'?'نشط':item.status==='trialing'?'تجريبي':item.status==='expired'?'منتهٍ':item.status==='cancelled'?'ملغى':item.status;
          return '<div class="admin-subscription-history-item"><strong>'+plan+' · '+status+'</strong><div class="muted">من '+dateText(item.starts_at)+' إلى '+dateText(item.ends_at)+'</div>'+(item.admin_note?'<div class="muted">ملاحظة: '+esc(item.admin_note)+'</div>':'')+'<div class="muted">أُنشئ في '+dateText(item.created_at)+'</div></div>';
        }).join(''):'<div class="muted">لا يوجد سجل اشتراكات لهذا المتجر.</div>')+'</div></details>':'';
        const subControls=isRoot&&!shop.is_demo
          ? '<div class="dash-actions" style="margin-top:8px"><button type="button" class="btn ghost" data-activate-sub="'+shop.id+'" data-plan="monthly">تفعيل / تجديد شهري (30 يوماً)</button><button type="button" class="btn ghost" data-activate-sub="'+shop.id+'" data-plan="yearly">تفعيل / تجديد سنوي (365 يوماً)</button></div>'
          : '';
        return '<article class="catalog-admin-item admin-shop-card" data-shop-card="'+shop.id+'" data-owner="'+shop.owner_id+'" data-search="'+esc([shop.name,merchant.display_name,merchant.phone,shop.address,shop.city,shop.area,gov,parent?.name||''].join(' ').toLowerCase())+'" data-status="'+shop.status+'" data-verified="'+String(shop.is_verified)+'" data-demo="'+String(shop.is_demo)+'">'+
          '<div class="dash-row" style="align-items:flex-start"><div style="flex:1;min-width:0"><strong>'+esc(shop.name)+'</strong><span class="tag">'+(isRoot?'متجر رئيسي':'فرع تابع لـ '+esc(parent?.name||'المتجر الرئيسي'))+'</span><div class="muted">'+esc(gov)+' · '+esc([shop.city,shop.area,shop.address].filter(Boolean).join('، ')||'لا يوجد عنوان')+'</div><div class="muted">أضيف في '+dateText(shop.created_at)+' · '+Number(offerCounts.get(shop.id)||0)+' عرض ('+Number(activeOfferCounts.get(shop.id)||0)+' نشط)</div><div class="dash-actions">'+contactSummary(shop.id)+'</div><div class="dash-actions">'+subscriptionSummary(shop)+'</div>'+subControls+subscriptionHistoryMarkup+'</div><div class="shop-admin-controls"><span class="tag">'+(shop.is_demo?'بيانات تجريبية':statusText(shop.status))+'</span><span class="tag">'+(shop.is_verified?'موثق':'غير موثق')+'</span><a class="btn ghost" href="'+base+'/shop/'+encodeURIComponent(shop.id)+'" target="_blank" rel="noopener">فتح صفحة المتجر</a></div></div>'+
          '<details class="admin-shop-edit"><summary class="btn ghost">تفاصيل المتجر وإدارته</summary><form class="formgrid admin-shop-form" data-shop="'+shop.id+'" data-is-branch="'+String(!isRoot)+'" style="margin-top:12px">'+
          (isRoot?field('اسم المتجر الرئيسي','asName'+shop.id,'text',shop.name,'required maxlength="120"'):'<div class="full muted">اسم الفرع موروث من المتجر الرئيسي ولا يمكن تغييره هنا.</div>')+
          '<div><label class="label" for="asGov'+shop.id+'">المحافظة</label><select class="field" id="asGov'+shop.id+'"><option value="">غير محددة</option>'+options(governoratesResult.data||[],'id','name_ar',shop.governorate_id)+'</select></div>'+
          field('المدينة','asCity'+shop.id,'text',shop.city||'')+field('المنطقة / الحي','asArea'+shop.id,'text',shop.area||'')+
          '<div class="full">'+field('العنوان التفصيلي','asAddress'+shop.id,'text',shop.address||'')+'</div>'+
          '<div class="full"><label class="label" for="asDesc'+shop.id+'">وصف المتجر</label><textarea class="field" id="asDesc'+shop.id+'" rows="2">'+esc(shop.description||'')+'</textarea></div>'+
          '<div><label class="label" for="asStatus'+shop.id+'">حالة المتجر</label><select class="field" id="asStatus'+shop.id+'"><option value="active" '+(shop.status==='active'?'selected':'')+'>نشط</option><option value="suspended" '+(shop.status==='suspended'?'selected':'')+'>موقوف</option></select></div>'+
          '<div><label class="label" for="asVerified'+shop.id+'">التوثيق</label><select class="field" id="asVerified'+shop.id+'"><option value="false" '+(!shop.is_verified?'selected':'')+'>غير موثق</option><option value="true" '+(shop.is_verified?'selected':'')+'>موثق</option></select></div>'+
          '<div class="full"><div class="muted">'+(shop.is_demo?'هذا متجر تجريبي. لا تستخدم بياناته على أنها بيانات متجر حقيقي.':'معرّف المتجر: '+esc(shop.id))+'</div><button class="btn" type="submit">حفظ بيانات المتجر</button><span class="admin-shop-message" role="status" aria-live="polite"></span></div></form></details></article>';
      }).join(''):'<div class="empty">لا توجد متاجر مسجلة لهذا التاجر حتى الآن.</div>';
    };
    const merchantGroups=merchants.slice();
    const knownOwners=new Set(merchantGroups.map(item=>item.user_id));
    shops.forEach(shop=>{
      if(!knownOwners.has(shop.owner_id)){
        knownOwners.add(shop.owner_id);
        merchantGroups.push({user_id:shop.owner_id,display_name:'مالك متجر (حساب غير مدرج كتاجر)',phone:null,created_at:null});
      }
    });
    const merchantCards=merchantGroups.map(merchant=>{
      const count=shopCountByOwner.get(merchant.user_id)||0;
      return '<article class="catalog-admin-item admin-merchant-card" data-merchant-card="'+merchant.user_id+'" data-search="'+esc([merchant.display_name,merchant.phone].join(' ').toLowerCase())+'">'+
        '<div class="dash-row" style="align-items:flex-start"><div><strong>'+esc(merchant.display_name||'تاجر دون اسم')+'</strong><div class="muted">'+esc(merchant.phone||'لم يسجل رقم هاتف')+' · انضم في '+dateText(merchant.created_at)+'</div><div class="muted">'+count+' متجر / فرع مسجل</div></div><span class="tag">حساب تاجر</span></div>'+
        '<details><summary class="btn ghost">عرض متاجر وفروع هذا التاجر</summary><div class="dash-list" style="margin-top:12px">'+merchantShopCards(merchant)+'</div></details></article>';
    }).join('');
    const branchRequestsHtml=branchRequests.length?'<div class="dash-list">'+branchRequests.map(req=>{
      const root=shopById.get(req.root_shop_id);
      const merchant=merchantById.get(req.owner_id);
      return '<article class="catalog-admin-item"><div class="dash-row"><div><strong>طلب فرع لمتجر '+esc(root?.name||'غير معروف')+'</strong><div class="muted">التاجر: '+esc(merchant?.display_name||'حساب غير معروف')+' · '+esc(merchant?.phone||'')+'</div><div class="muted">'+esc([req.city,req.area,req.address].filter(Boolean).join('، '))+'</div><div class="muted">أرسل في '+dateText(req.created_at)+'</div><div class="dash-actions">'+(req.phone?'<span class="tag">هاتف: '+esc(req.phone)+'</span>':'')+(req.whatsapp?'<span class="tag">واتساب: '+esc(req.whatsapp)+'</span>':'')+'</div></div><div class="dash-actions"><button type="button" class="btn" data-review-branch="'+req.id+'" data-action="approve">موافقة وإنشاء الفرع</button><button type="button" class="btn ghost" data-review-branch="'+req.id+'" data-action="reject">رفض الطلب</button></div></div></article>';
    }).join('')+'</div>':'<div class="empty">لا توجد طلبات فروع معلقة.</div>';
    target.innerHTML=shell('طلبات إضافة الفروع','لا يظهر أي فرع جديد للعملاء قبل موافقة المدير. تتم الموافقة وإنشاء الفرع في عملية واحدة.',
      branchRequestsHtml)+
      shell('إدارة التجار والمتاجر والفروع','إدارة المتاجر الرئيسية وفروعها والاشتراكات. اشتراك المتجر الرئيسي يشمل جميع فروعه.',
      stats([stat(merchants.length,'حسابات التجار'),stat(shops.filter(x=>!x.is_demo).length,'متاجر وفروع فعلية'),stat(rootCount,'متاجر رئيسية'),stat(branchCount,'فروع'),stat(activeCount,'متاجر نشطة'),stat(suspendedCount,'متاجر موقوفة'),stat(verifiedCount,'متاجر موثقة')])+
      '<div class="formgrid"><div><label class="label" for="adminShopSearch">بحث باسم التاجر أو المتجر أو الهاتف أو العنوان</label><input class="field" id="adminShopSearch" type="search" placeholder="اكتب كلمة للبحث"></div><div><label class="label" for="adminShopFilter">تصفية حسب الحالة</label><select class="field" id="adminShopFilter"><option value="all">كل الحالات</option><option value="active">نشط</option><option value="suspended">موقوف</option><option value="verified">موثق</option><option value="unverified">غير موثق</option><option value="demo">تجريبي</option></select></div><div class="full shop-pagination"><label class="muted">سجلات الصفحة <select class="field" id="adminShopPageSize"><option value="10">10</option><option value="20">20</option><option value="50">50</option></select></label><span class="muted" id="adminShopPageInfo"></span><button type="button" class="btn ghost" id="adminShopPrev" disabled>السابق</button><button type="button" class="btn ghost" id="adminShopNext">التالي</button></div></div>'+
      '<style>#adminMerchantCards.admin-flat-shop-view{display:block}#adminMerchantCards.admin-flat-shop-view>.admin-merchant-card{display:contents}#adminMerchantCards.admin-flat-shop-view>.admin-merchant-card>div.dash-row{display:none}#adminMerchantCards.admin-flat-shop-view>.admin-merchant-card>details{display:contents}#adminMerchantCards.admin-flat-shop-view>.admin-merchant-card>details>summary{display:none}#adminMerchantCards.admin-flat-shop-view .admin-shop-card{margin:10px 0}</style>'+
      '<p class="muted">يمكن إيقاف فرع دون التأثير على بقية الفروع. إيقاف المتجر الرئيسي يوقف ظهوره وجميع فروعه.</p>')+
      '<div class="dash-row" style="justify-content:flex-start;gap:8px;margin:14px 0"><button type="button" class="btn" id="adminViewMerchants">عرض التجار</button><button type="button" class="btn ghost" id="adminViewShops">عرض المتاجر</button></div>'+
      shell('دليل التجار والمتاجر','يمكنك التبديل بين حسابات التجار وسجلات المتاجر.',
        merchantCards?'<div class="dash-list" id="adminMerchantCards">'+merchantCards+'</div>':'<div class="empty">لا توجد حسابات تجار.</div>');
    let shopPage=1;
    const applyFilters=()=>{
      const term=$('adminShopSearch').value.trim().toLowerCase();
      const filter=$('adminShopFilter').value;
      const allShopCards=[...target.querySelectorAll('.admin-shop-card')];
      const filteredShops=allShopCards.filter(shop=>{
        const merchantCard=shop.closest('.admin-merchant-card');
        const merchantMatch=!term||String(merchantCard?.dataset.search||'').includes(term);
        const matchText=!term||String(shop.dataset.search||'').includes(term)||merchantMatch;
        const matchStatus=filter==='all'||(filter==='verified'?shop.dataset.verified==='true':filter==='unverified'?shop.dataset.verified==='false':filter==='demo'?shop.dataset.demo==='true':shop.dataset.status===filter);
        return matchText&&matchStatus;
      });
      const pageSize=Number($('adminShopPageSize').value)||10;
      const totalPages=Math.max(1,Math.ceil(filteredShops.length/pageSize));
      shopPage=Math.min(Math.max(1,shopPage),totalPages);
      const first=(shopPage-1)*pageSize;
      const visibleSet=new Set(filteredShops.slice(first,first+pageSize));
      target.querySelectorAll('.admin-merchant-card').forEach(card=>{
        const shopsInCard=[...card.querySelectorAll('.admin-shop-card')];
        const merchantMatch=!term||String(card.dataset.search||'').includes(term);
        let visibleShops=0;
        shopsInCard.forEach(shop=>{
          const visible=visibleSet.has(shop);
          shop.hidden=!visible;if(visible)visibleShops++;
        });
        card.hidden=visibleShops===0&&!(shopsInCard.length===0&&merchantMatch&&filter==='all');
      });
      $('adminShopPageInfo').textContent=filteredShops.length?'عرض '+(first+1)+'–'+Math.min(first+pageSize,filteredShops.length)+' من '+filteredShops.length+' متجر':'لا توجد نتائج';
      $('adminShopPrev').disabled=shopPage<=1;
      $('adminShopNext').disabled=shopPage>=totalPages;
    };
    const merchantViewButton=$('adminViewMerchants');
    const shopViewButton=$('adminViewShops');
    const setDirectoryView=view=>{
      const cards=$('adminMerchantCards');
      const isShopView=view==='shops';
      cards.classList.toggle('admin-flat-shop-view',isShopView);
      cards.querySelectorAll('.admin-merchant-card details').forEach(details=>{details.open=isShopView;});
      merchantViewButton.classList.toggle('ghost',isShopView);
      shopViewButton.classList.toggle('ghost',!isShopView);
      merchantViewButton.setAttribute('aria-pressed',String(!isShopView));
      shopViewButton.setAttribute('aria-pressed',String(isShopView));
    };
    merchantViewButton.addEventListener('click',()=>setDirectoryView('merchants'));
    shopViewButton.addEventListener('click',()=>setDirectoryView('shops'));
    setDirectoryView('merchants');
    $('adminShopSearch').addEventListener('input',()=>{shopPage=1;applyFilters();});
    $('adminShopFilter').addEventListener('change',()=>{shopPage=1;applyFilters();});
    $('adminShopPageSize').addEventListener('change',()=>{shopPage=1;applyFilters();});
    $('adminShopPrev').addEventListener('click',()=>{shopPage--;applyFilters();});
    $('adminShopNext').addEventListener('click',()=>{shopPage++;applyFilters();});
    applyFilters();
    target.querySelectorAll('[data-review-branch]').forEach(button=>button.addEventListener('click',async()=>{
      const id=button.dataset.reviewBranch,action=button.dataset.action;
      button.disabled=true;
      const result=await supabase.rpc('admin_review_shop_branch_request',{p_request_id:id,p_action:action,p_admin_note:null});
      if(result.error){alert(result.error.message);button.disabled=false;return;}
      alert(action==='approve'?'تمت الموافقة وإنشاء الفرع.':'تم رفض طلب الفرع.');
      renderTab('shops','تم تحديث بيانات المتجر بنجاح.');
    }));
    target.querySelectorAll('[data-activate-sub]').forEach(button=>button.addEventListener('click',async()=>{
      const rootId=button.dataset.activateSub,plan=button.dataset.plan;
      if(!confirm(plan==='monthly'?'تفعيل اشتراك شهري لهذا المتجر الرئيسي لمدة 30 يوماً؟':'تفعيل اشتراك سنوي لهذا المتجر الرئيسي لمدة 365 يوماً؟'))return;
      const adminNote=prompt('ملاحظة إدارية اختيارية لهذا التجديد:');
      if(adminNote===null)return;
      button.disabled=true;
      const result=await supabase.rpc('admin_activate_shop_subscription',{p_root_shop_id:rootId,p_plan_code:plan,p_admin_note:adminNote.trim()||null});
      if(result.error){alert(result.error.message);button.disabled=false;return;}
      alert('تم تفعيل الاشتراك بنجاح.');
      renderTab('shops','تم تحديث بيانات المتجر بنجاح.');
    }));
    target.querySelectorAll('.admin-shop-form').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();
      const button=form.querySelector('button[type="submit"]');
      const message=form.querySelector('.admin-shop-message');
      button.disabled=true;message.innerHTML='';
      const id=form.dataset.shop;
      const payload={
        governorate_id:$('asGov'+id).value?Number($('asGov'+id).value):null,
        city:$('asCity'+id).value.trim()||null,
        area:$('asArea'+id).value.trim()||null,
        address:$('asAddress'+id).value.trim()||null,
        description:$('asDesc'+id).value.trim()||null,
        status:$('asStatus'+id).value,
        is_verified:$('asVerified'+id).value==='true'
      };
      if(form.dataset.isBranch!=='true')payload.name=$('asName'+id).value.trim();
      if(form.dataset.isBranch!=='true'&&!payload.name){message.innerHTML=note('اسم المتجر مطلوب.','error');button.disabled=false;return;}
      try{
        const saved=await supabase.from('shops').update(payload).eq('id',id).select('id').single();
        if(saved.error)throw saved.error;
        message.innerHTML=note('تم حفظ بيانات المتجر.','ok');
        await renderTab('shops','تم تحديث بيانات المتجر بنجاح.');
      }catch(error){
        message.innerHTML=note(error.message||'تعذر حفظ بيانات المتجر.','error');
        button.disabled=false;
      }
    }));
  }

  async function adminTaxonomy(target) {
    const [cats,brands]=await Promise.all([
      query(supabase.from('categories').select('id,name_ar,slug,parent_id,sort_order').order('sort_order')),
      query(supabase.from('brands').select('id,name,slug,logo_url,sort_order').order('sort_order').order('name'))
    ]);
    const descendantsOf = id => {
      const blocked=new Set([String(id)]);let changed=true;
      while(changed){changed=false;cats.data.forEach(cat=>{if(cat.parent_id!=null&&blocked.has(String(cat.parent_id))&&!blocked.has(String(cat.id))){blocked.add(String(cat.id));changed=true;}});}
      return blocked;
    };
    const categoryOptions = (item) => {
      const blocked=descendantsOf(item.id);
      return '<option value="">قسم رئيسي</option>'+cats.data.filter(parent=>!blocked.has(String(parent.id))).map(parent=>'<option value="'+esc(parent.id)+'" '+(String(parent.id)===String(item.parent_id)?'selected':'')+'>'+esc(parent.name_ar)+'</option>').join('');
    };
    const normalizedCategoryName = value => String(value||'').trim().replace(/\s+/g,' ').toLocaleLowerCase();
    target.innerHTML=shell('إضافة قسم','الأقسام مرتبطة بمنتجات وطلبات؛ لا نوفر الحذف المباشر لتجنب كسر العلاقات.',
      '<form id="newCategory" class="formgrid">'+field('اسم القسم بالعربية','ncName','text','','required')+
      '<div><label class="label">القسم الأب (اختياري)</label><select class="field" id="ncParent"><option value="">قسم رئيسي</option>'+options(cats.data||[],'id','name_ar')+'</select></div>'+
      field('ترتيب العرض','ncSort','number','0')+'<div class="full"><button class="btn">إضافة القسم</button><span id="ncMessage"></span></div></form>');
    $('newCategory').addEventListener('submit',async event=>{
      event.preventDefault();const name=$('ncName').value.trim(),parentId=$('ncParent').value?Number($('ncParent').value):null;
      const duplicate=cats.data.some(cat=>(cat.parent_id==null?null:Number(cat.parent_id))===parentId&&normalizedCategoryName(cat.name_ar)===normalizedCategoryName(name));
      if(!name){$('ncMessage').innerHTML=note('أدخل اسم القسم.','error');return;}
      if(duplicate){$('ncMessage').innerHTML=note('يوجد قسم بهذا الاسم ضمن القسم الأب نفسه. اختر اسمًا آخر.','error');return;}
      const result=await supabase.from('categories').insert({name_ar:name,parent_id:parentId,sort_order:Number($('ncSort').value||0),slug:'category-'+Date.now()});
      $('ncMessage').innerHTML=note((result.error?.code==='23505'||String(result.error?.message||'').includes('categories_unique_name_per_parent'))?'يوجد قسم بهذا الاسم ضمن القسم الأب نفسه. اختر اسماً آخر أو أباً مختلفاً.':(result.error?.message||'تمت إضافة القسم.'),''+(result.error?'error':'ok'));if(!result.error)renderTab('categories','تم حفظ التغييرات على الأقسام والعلامات التجارية.');
    });
    target.insertAdjacentHTML('beforeend',shell('الأقسام الحالية','',
      tableToolsMarkup('adminCategoriesTools','ابحث باسم القسم...')+
      (cats.data.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>اسم القسم</th><th>المعرّف</th><th>القسم الأب</th><th>الترتيب</th></tr></thead><tbody>'+cats.data.map(item=>'<tr data-page-row data-search="'+esc(item.name_ar.toLowerCase())+'"><td><form class="category-edit" data-category="'+item.id+'"><input class="field" name="name_ar" required maxlength="120" value="'+esc(item.name_ar)+'"><button class="btn ghost" type="submit">حفظ الاسم</button><span class="muted" role="status"></span></form></td><td>'+item.id+'</td><td><form class="category-parent-edit" data-category="'+item.id+'" style="display:grid;gap:6px;min-width:170px"><label class="muted" style="font-size:12px">اختر القسم الأب</label><select class="field" name="parent_id" aria-label="اختر القسم الأب">'+categoryOptions(item)+'</select><button class="btn ghost" type="submit">حفظ القسم الأب</button><span class="muted" role="status"></span></form></td><td><form class="category-order-edit" data-category="'+item.id+'"><input class="field" name="sort_order" type="number" min="0" step="1" value="'+esc(item.sort_order)+'"><button class="btn ghost" type="submit">حفظ</button><span class="muted" role="status"></span></form></td></tr>').join('')+'</tbody></table></div>':'<div class="empty">لا توجد أقسام.</div>')));
    bindTableTools(target,'adminCategoriesTools');
    target.querySelectorAll('.category-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const button=form.querySelector('button'),message=form.querySelector('[role="status"]'),name=form.elements.name_ar.value.trim();
      if(!name){message.textContent='أدخل اسم القسم.';return;}
      const current=cats.data.find(cat=>String(cat.id)===String(form.dataset.category));
      if(cats.data.some(cat=>String(cat.id)!==String(form.dataset.category)&&(cat.parent_id==null?null:Number(cat.parent_id))===(current?.parent_id==null?null:Number(current?.parent_id))&&normalizedCategoryName(cat.name_ar)===normalizedCategoryName(name))){message.textContent='يوجد قسم بهذا الاسم ضمن القسم الأب نفسه.';return;}
      button.disabled=true;const saved=await supabase.from('categories').update({name_ar:name}).eq('id',form.dataset.category);
      if(saved.error){message.textContent=(saved.error.code==='23505'||String(saved.error.message||'').includes('categories_unique_name_per_parent'))?'يوجد قسم بهذا الاسم ضمن القسم الأب نفسه.':saved.error.message;button.disabled=false;return;}
      renderTab('categories','تم تحديث اسم القسم.');
    }));
    target.querySelectorAll('.category-parent-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const button=form.querySelector('button'),message=form.querySelector('[role="status"]'),parentValue=form.elements.parent_id.value,parentId=parentValue?Number(parentValue):null;
      const current=cats.data.find(cat=>String(cat.id)===String(form.dataset.category));
      if(parentId!==null&&descendantsOf(current.id).has(String(parentId))){message.textContent='لا يمكن اختيار القسم نفسه أو أحد أقسامه الفرعية.';return;}
      if(parentId!==null&&cats.data.some(cat=>String(cat.id)!==String(current.id)&&Number(cat.parent_id)===parentId&&normalizedCategoryName(cat.name_ar)===normalizedCategoryName(current.name_ar))){message.textContent='يوجد قسم بالاسم نفسه ضمن القسم الأب المختار.';return;}
      button.disabled=true;const saved=await supabase.from('categories').update({parent_id:parentId}).eq('id',form.dataset.category);
      if(saved.error){message.textContent=(saved.error.code==='23505'||String(saved.error.message||'').includes('categories_unique_name_per_parent'))?'يوجد قسم بالاسم نفسه ضمن القسم الأب المختار. اختر أباً آخر.':saved.error.message;button.disabled=false;return;}
      renderTab('categories','تم تغيير القسم الأب بنجاح.');
    }));
    target.querySelectorAll('.category-order-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const button=form.querySelector('button'),message=form.querySelector('[role="status"]'),order=Number(form.elements.sort_order.value);
      if(!Number.isInteger(order)||order<0){message.textContent='الترتيب يجب أن يكون صفرًا أو أكبر.';return;}
      button.disabled=true;const saved=await supabase.from('categories').update({sort_order:order}).eq('id',form.dataset.category);
      if(saved.error){message.textContent=saved.error.message;button.disabled=false;return;}
      renderTab('categories','تم تحديث ترتيب القسم.');
    }));
    target.querySelectorAll('.brand-edit').forEach(form=>form.addEventListener('submit',async event=>{
      event.preventDefault();const button=form.querySelector('button'),message=form.querySelector('[role="status"]'),name=form.elements.name.value.trim(),logoUrl=form.elements.logo_url.value.trim()||null,sortOrder=Number(form.elements.sort_order.value);
      if(!name||!Number.isInteger(sortOrder)||sortOrder<0){message.textContent='تحقق من اسم العلامة وترتيبها.';return;}
      button.disabled=true;const saved=await supabase.from('brands').update({name,logo_url:logoUrl,sort_order:sortOrder}).eq('id',form.dataset.brand);
      if(saved.error){message.textContent=saved.error.message;button.disabled=false;return;}
      renderTab('categories','تم تحديث العلامة التجارية.');
    }));
    
    target.insertAdjacentHTML('beforeend',shell('إضافة علامة تجارية','',
      '<form id="newBrand" class="formgrid">'+field('اسم العلامة التجارية','nbName','text','','required')+field('ترتيب العرض','nbSort','number','0','min="0" step="1"')+'<div class="full"><button class="btn">إضافة العلامة</button><span id="nbMessage"></span></div></form>'));
    $('newBrand').addEventListener('submit',async event=>{
      event.preventDefault();const name=$('nbName').value.trim();
      const slug='brand-'+Date.now();
      const sortOrder=Number($('nbSort').value||0);const result=await supabase.from('brands').insert({name,slug,sort_order:sortOrder});
      $('nbMessage').innerHTML=note(result.error?.message||'تمت إضافة العلامة التجارية.',''+(result.error?'error':'ok'));if(!result.error)renderTab('categories','تم حفظ التغييرات على الأقسام والعلامات التجارية.');
    });
    target.insertAdjacentHTML('beforeend',shell('العلامات التجارية','',tableToolsMarkup('adminBrandsTools','ابحث باسم العلامة التجارية...')+(brands.data.length?'<div class="table-scroll"><table class="admin-data-table"><thead><tr><th>العلامة التجارية</th><th>المعرّف النصي</th></tr></thead><tbody>'+brands.data.map(item=>'<tr data-page-row data-search="'+esc(item.name.toLowerCase())+'"><td><form class="brand-edit" data-brand="'+item.id+'"><input class="field" name="name" required maxlength="120" value="'+esc(item.name)+'"><input class="field" name="logo_url" type="url" maxlength="2000" placeholder="رابط الشعار" value="'+esc(item.logo_url||'')+'"><input class="field" name="sort_order" type="number" min="0" step="1" aria-label="ترتيب العرض" value="'+esc(item.sort_order??0)+'"><button class="btn ghost" type="submit">حفظ العلامة</button><span class="muted" role="status"></span></form></td><td>'+esc(item.slug)+'</td></tr>').join('')+'</tbody></table></div>':'<div class="empty">لا توجد علامات تجارية.</div>')));
    bindTableTools(target,'adminBrandsTools');
  }

  async function adminProfile(target) { return profilePanel(target); }
  return {open,openNotifications:()=>open('notifications')};
}
