import router from '@system.router';

// Splash page avoids freezing GT 4 when initializing WearEngine right at cold launch.
export default {
    onShow: function () {
        setTimeout(function () {
            router.replace({ uri: 'pages/nav/nav' });
        }, 250);
    }
};
